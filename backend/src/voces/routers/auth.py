from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from voces import moderation
from voces.config import Settings, get_settings
from voces.db import get_session
from voces.deps import require_user
from voces.limits import RateLimiter, client_ip
from voces.schemas import LoginIn, RegisterIn, TokenOut, UserOut
from voces.security import hash_password, make_token, verify_password

router = APIRouter(prefix="/auth", tags=["auth"])

login_by_account = RateLimiter(10, 15 * 60)
login_by_ip = RateLimiter(60, 15 * 60)
register_by_ip = RateLimiter(10, 60 * 60)
register_tries_by_ip = RateLimiter(60, 60 * 60)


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
        text("SELECT id, password_hash FROM users WHERE email = :email"),
        {"email": email},
    ).mappings().first()
    if row is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "No hay ninguna cuenta con ese email")
    if not verify_password(payload.password, row["password_hash"]):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "La contraseña no coincide")
    return TokenOut(access_token=make_token(row["id"], settings))


@router.get("/me", response_model=UserOut)
def me(user: Annotated[dict, Depends(require_user)]) -> UserOut:
    return UserOut(**user)
