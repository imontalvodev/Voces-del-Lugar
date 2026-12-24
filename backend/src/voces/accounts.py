"""Recuperar la contraseña y borrar la cuenta."""

import hashlib
import hmac
import logging
import secrets
from smtplib import SMTPRecipientsRefused
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import text
from sqlalchemy.orm import Session

from voces.config import Settings
from voces.db import session_scope
from voces.mail import Mailer
from voces.security import hash_password

logger = logging.getLogger(__name__)

CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 8
CODE_MINUTES = 30
MAX_ATTEMPTS = 1000
SENTINEL_EMAIL = "cuenta-borrada@vocesdellugar.invalid"
SENTINEL_NAME = "Cuenta borrada"
BAD_CODE = "El código no vale o ha caducado. Pide otro."


def _code(settings: Settings, user_id: UUID, nonce: str) -> str:
    digest = hmac.new(settings.jwt_secret.encode(), f"{user_id}:{nonce}".encode(), hashlib.sha256).digest()
    number = int.from_bytes(digest, "big")
    letters = []
    for _ in range(CODE_LENGTH):
        number, index = divmod(number, len(CODE_ALPHABET))
        letters.append(CODE_ALPHABET[index])
    return "".join(letters)


def send_reset(mailer: Mailer, settings: Settings, email: str) -> None:
    """Corre después de responder: así no se nota si la cuenta existe."""
    with session_scope() as session:
        user_id = session.execute(
            text("SELECT id FROM users WHERE email = :email AND email <> :sentinel FOR NO KEY UPDATE"),
            {"email": email, "sentinel": SENTINEL_EMAIL},
        ).scalar_one_or_none()
        if user_id is None:
            return
        nonce = session.execute(
            text(
                """
                INSERT INTO password_resets (user_id, nonce, attempts, expires_at)
                VALUES (:user_id, :nonce, 0, now() + make_interval(mins => :minutes))
                ON CONFLICT (user_id) DO UPDATE
                SET nonce = CASE
                        WHEN password_resets.expires_at > now() AND password_resets.attempts < :max
                        THEN password_resets.nonce ELSE EXCLUDED.nonce END,
                    attempts = CASE
                        WHEN password_resets.expires_at > now() AND password_resets.attempts < :max
                        THEN password_resets.attempts ELSE 0 END,
                    expires_at = EXCLUDED.expires_at
                RETURNING nonce
                """
            ),
            {
                "user_id": user_id,
                "nonce": secrets.token_urlsafe(16),
                "minutes": CODE_MINUTES,
                "max": MAX_ATTEMPTS,
            },
        ).scalar_one()
        session.commit()
    code = _code(settings, user_id, nonce)
    body = (
        f"Tu código para cambiar la contraseña es {code[:4]}-{code[4:]}\n\n"
        f"Dura {CODE_MINUTES} minutos.\n\n"
        "Si no lo has pedido tú, ignora este correo."
    )
    try:
        mailer.send(email, "Tu código para cambiar la contraseña", body)
    except SMTPRecipientsRefused:
        # La traza de este error lleva la dirección.
        logger.error("El servidor de correo ha rechazado al destinatario del código")
    except Exception:
        logger.exception("No se ha podido mandar el correo con el código")


def reset_password(session: Session, settings: Settings, email: str, code: str, password: str) -> tuple[UUID, int]:
    code = "".join(code.split()).replace("-", "").upper()
    # Primero la cuenta y luego el código, en el mismo orden que al borrar.
    user_id = session.execute(
        text("SELECT id FROM users WHERE email = :email FOR NO KEY UPDATE"),
        {"email": email},
    ).scalar_one_or_none()
    row = None
    if user_id is not None:
        row = session.execute(
            text(
                """
                SELECT nonce, attempts, expires_at > clock_timestamp() AS alive
                FROM password_resets WHERE user_id = :user_id FOR UPDATE
                """
            ),
            {"user_id": user_id},
        ).mappings().first()
    if row is None or not row["alive"] or row["attempts"] >= MAX_ATTEMPTS:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, BAD_CODE)
    expected = _code(settings, user_id, row["nonce"])
    if not hmac.compare_digest(code.encode(errors="replace"), expected.encode()):
        session.execute(
            text("UPDATE password_resets SET attempts = attempts + 1 WHERE user_id = :user_id"),
            {"user_id": user_id},
        )
        session.commit()
        raise HTTPException(status.HTTP_400_BAD_REQUEST, BAD_CODE)
    version = session.execute(
        text(
            """
            UPDATE users SET password_hash = :password_hash, token_version = token_version + 1
            WHERE id = :user_id
            RETURNING token_version
            """
        ),
        {"user_id": user_id, "password_hash": hash_password(password)},
    ).scalar_one()
    session.execute(text("DELETE FROM password_resets WHERE user_id = :user_id"), {"user_id": user_id})
    session.commit()
    return user_id, version


def delete_account(session: Session, user_id: UUID, keep_stories: bool) -> list[str]:
    """Borra la cuenta y devuelve las claves de los ficheros que sobran."""
    values = {"user_id": user_id}
    session.execute(text("SELECT 1 FROM users WHERE id = :user_id FOR UPDATE"), values)
    stories = session.execute(
        text("SELECT id, place_id, status FROM stories WHERE author_id = :user_id ORDER BY id FOR UPDATE"),
        values,
    ).mappings().all()
    kept = [s["id"] for s in stories if keep_stories and s["status"] == "published"]
    doomed = [s["id"] for s in stories if s["id"] not in kept]
    keys = list(
        session.execute(
            text("SELECT storage_key FROM media_assets WHERE story_id = ANY(CAST(:ids AS uuid[]))"),
            {"ids": doomed},
        ).scalars()
    )
    if kept:
        session.execute(
            text(
                """
                UPDATE stories
                SET author_id = :sentinel,
                    -- En una historia propia, quien la cuenta es quien se va.
                    narrator_name = CASE WHEN consent_by = 'self' THEN NULL ELSE narrator_name END,
                    narrator_relation = CASE WHEN consent_by = 'self' THEN NULL ELSE narrator_relation END,
                    person_id = CASE WHEN consent_by = 'self' THEN NULL ELSE person_id END
                WHERE id = ANY(CAST(:ids AS uuid[]))
                """
            ),
            {"sentinel": _sentinel_id(session), "ids": kept},
        )
    session.execute(text("DELETE FROM stories WHERE id = ANY(CAST(:ids AS uuid[]))"), {"ids": doomed})
    session.execute(
        text(
            """
            DELETE FROM people p
            WHERE p.created_by = :user_id
              AND NOT EXISTS (SELECT 1 FROM stories s WHERE s.person_id = p.id)
            """
        ),
        values,
    )
    # Primero se bloquean: la consulta siguiente ya ve las historias que hayan entrado entretanto.
    places = list(
        session.execute(
            text(
                """
                SELECT id FROM places
                WHERE id = ANY(CAST(:ids AS uuid[])) OR created_by = :user_id
                ORDER BY id FOR UPDATE
                """
            ),
            {"ids": [s["place_id"] for s in stories], "user_id": user_id},
        ).scalars()
    )
    session.execute(
        text(
            """
            DELETE FROM places p
            WHERE p.id = ANY(CAST(:ids AS uuid[]))
              AND NOT EXISTS (SELECT 1 FROM stories s WHERE s.place_id = p.id)
            """
        ),
        {"ids": places},
    )
    session.execute(text("DELETE FROM users WHERE id = :user_id"), values)
    session.commit()
    return keys


def _sentinel_id(session: Session) -> UUID:
    session.execute(
        text(
            """
            INSERT INTO users (email, password_hash, display_name, role)
            VALUES (:email, :password_hash, :display_name, 'contributor')
            ON CONFLICT (email) DO NOTHING
            """
        ),
        {
            "email": SENTINEL_EMAIL,
            "password_hash": hash_password(secrets.token_urlsafe(32)),
            "display_name": SENTINEL_NAME,
        },
    )
    return session.execute(
        text("SELECT id FROM users WHERE email = :email"), {"email": SENTINEL_EMAIL}
    ).scalar_one()
