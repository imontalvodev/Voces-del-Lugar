from datetime import UTC, datetime, timedelta
from uuid import UUID

import bcrypt
import jwt
from fastapi import HTTPException, status

from voces.config import Settings


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()


def verify_password(password: str, password_hash: str) -> bool:
    # bcrypt no admite más de 72 bytes, y ninguna cuenta tiene una clave así.
    if len(password.encode()) > 72:
        return False
    return bcrypt.checkpw(password.encode(), password_hash.encode())


def make_token(user_id: UUID, settings: Settings, version: int = 0) -> str:
    payload = {
        "sub": str(user_id),
        "v": version,
        "exp": datetime.now(UTC) + timedelta(days=settings.jwt_ttl_days),
    }
    return jwt.encode(payload, settings.jwt_secret, algorithm="HS256")


def read_token(token: str, settings: Settings) -> tuple[UUID, int]:
    try:
        payload = jwt.decode(token, settings.jwt_secret, algorithms=["HS256"])
        user_id = UUID(payload["sub"])
        version = payload.get("v", 0)
        # bool es subclase de int y no vale como versión.
        if type(version) is not int:
            raise ValueError("v")
        return user_id, version
    except (jwt.PyJWTError, ValueError, KeyError, TypeError, AttributeError) as exc:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Sesión no válida") from exc
