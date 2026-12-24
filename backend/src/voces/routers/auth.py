from contextlib import suppress
from pathlib import Path
from typing import Annotated

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, status
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from voces import accounts, moderation
from voces.config import Settings, get_settings
from voces.db import get_session
from voces.deps import require_user
from voces.limits import RateLimiter, client_ip
from voces.mail import Mailer, get_mailer
from voces.schemas import DeleteAccountIn, ForgotIn, LoginIn, RegisterIn, ResetIn, TokenOut, UserOut
from voces.security import hash_password, make_token, verify_password

router = APIRouter(prefix="/auth", tags=["auth"])

login_by_account = RateLimiter(10, 15 * 60)
login_by_ip = RateLimiter(60, 15 * 60)
register_by_ip = RateLimiter(10, 60 * 60)
register_tries_by_ip = RateLimiter(60, 60 * 60)
forgot_by_ip = RateLimiter(10, 60 * 60)
forgot_by_ip_account = RateLimiter(3, 60 * 60)
forgot_by_account = RateLimiter(10, 60 * 60)
reset_by_ip = RateLimiter(20, 60 * 60)
delete_by_account = RateLimiter(10, 15 * 60)


@router.post("/register", response_model=TokenOut, status_code=status.HTTP_201_CREATED)
def register(
    payload: RegisterIn,
    request: Request,
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> TokenOut:
    ip = client_ip(request)
    register_tries_by_ip.check(ip)
    display_name = payload.display_name.strip()
    if moderation.hold_reason(display_name):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Ese nombre no se puede usar")
    email = payload.email.lower()
    exists = session.execute(
        text("SELECT 1 FROM users WHERE email = :email"),
        {"email": email},
    ).first()
    if exists:
        raise HTTPException(status.HTTP_409_CONFLICT, "Ese email ya tiene cuenta")
    # Equivocarse no gasta: en una casa o una escuela comparten IP.
    register_by_ip.check(ip)
    try:
        user_id = session.execute(
            text(
                """
                INSERT INTO users (email, password_hash, display_name, role)
                VALUES (:email, :password_hash, :display_name, 'contributor')
                RETURNING id
                """
            ),
            {
                "email": email,
                "password_hash": hash_password(payload.password),
                "display_name": display_name,
            },
        ).scalar_one()
        session.commit()
    except IntegrityError:
        session.rollback()
        raise HTTPException(status.HTTP_409_CONFLICT, "Ese email ya tiene cuenta") from None
    return TokenOut(access_token=make_token(user_id, settings))


@router.post("/login", response_model=TokenOut)
def login(
    payload: LoginIn,
    request: Request,
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> TokenOut:
    ip = client_ip(request)
    email = payload.email.lower()
    login_by_ip.check(ip)
    login_by_account.check(f"{ip} {email}")
    row = session.execute(
        text("SELECT id, password_hash, token_version FROM users WHERE email = :email"),
        {"email": email},
    ).mappings().first()
    if row is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "No hay ninguna cuenta con ese email")
    if not verify_password(payload.password, row["password_hash"]):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "La contraseña no coincide")
    return TokenOut(access_token=make_token(row["id"], settings, row["token_version"]))


@router.post("/forgot", status_code=status.HTTP_202_ACCEPTED)
def forgot(
    payload: ForgotIn,
    request: Request,
    background: BackgroundTasks,
    mailer: Annotated[Mailer, Depends(get_mailer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> dict:
    ip = client_ip(request)
    email = payload.email.lower()
    forgot_by_ip.check(ip)
    if not mailer.ready:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            "Ahora mismo no podemos mandar correos. Prueba más tarde.",
        )
    forgot_by_ip_account.check(f"{ip} {email}")
    try:
        forgot_by_account.check(email)
    except HTTPException:
        return {}
    background.add_task(accounts.send_reset, mailer, settings, email)
    return {}


@router.post("/reset", response_model=TokenOut)
def reset(
    payload: ResetIn,
    request: Request,
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> TokenOut:
    reset_by_ip.check(client_ip(request))
    user_id, version = accounts.reset_password(
        session, settings, payload.email.lower(), payload.code, payload.password
    )
    return TokenOut(access_token=make_token(user_id, settings, version))


@router.get("/me", response_model=UserOut)
def me(user: Annotated[dict, Depends(require_user)]) -> UserOut:
    return UserOut(**user)


@router.post("/me/delete", status_code=status.HTTP_204_NO_CONTENT)
def delete_me(
    payload: DeleteAccountIn,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> None:
    delete_by_account.check(str(user["id"]))
    password_hash = session.execute(
        text("SELECT password_hash FROM users WHERE id = :id"), {"id": user["id"]}
    ).scalar_one()
    if not verify_password(payload.password, password_hash):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "La contraseña no coincide")
    for key in accounts.delete_account(session, user["id"], payload.keep_stories):
        path = Path(settings.media_root) / key
        with suppress(OSError):
            path.unlink(missing_ok=True)
        with suppress(OSError):
            path.parent.rmdir()
