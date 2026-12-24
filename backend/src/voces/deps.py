from typing import Annotated
from uuid import UUID

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import text
from sqlalchemy.orm import Session

from voces.config import Settings, get_settings
from voces.db import get_session
from voces.security import read_token

bearer = HTTPBearer(auto_error=False)


def load_user(session: Session, user_id: UUID, token_version: int | None = None) -> dict:
    row = session.execute(
        text(
            """
            SELECT id, email, display_name, role, preferred_lang, token_version
            FROM users WHERE id = :id
            """
        ),
        {"id": user_id},
    ).mappings().first()
    if row is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "La cuenta ya no existe")
    user = dict(row)
    current_version = user.pop("token_version")
    if token_version is not None and token_version != current_version:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Sesión no válida")
    return user


def require_user(
    session: Annotated[Session, Depends(get_session)],
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> dict:
    if credentials is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Hace falta entrar")
    user_id, version = read_token(credentials.credentials, settings)
    return load_user(session, user_id, version)


def optional_user(
    session: Annotated[Session, Depends(get_session)],
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> dict | None:
    if credentials is None:
        return None
    # Una sesión caducada no quita leer lo que es público.
    try:
        return require_user(session, credentials, settings)
    except HTTPException:
        return None
