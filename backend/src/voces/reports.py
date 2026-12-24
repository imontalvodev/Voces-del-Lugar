"""Denuncias de historias publicadas y cuándo bastan para ocultarlas."""

import hashlib
import hmac
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import text
from sqlalchemy.orm import Session

from voces import moderation
from voces.config import Settings
from voces.schemas import ReportIn


def report_story(
    session: Session,
    story_id: UUID,
    *,
    user_id: UUID | None,
    ip: str,
    payload: ReportIn,
    settings: Settings,
) -> str | None:
    """Guarda la denuncia: 'hidden' si la oculta, 'family' si es una petición de familia que no."""
    story = session.execute(
        text("SELECT author_id, status FROM stories WHERE id = :id FOR UPDATE"),
        {"id": story_id},
    ).mappings().first()
    if story is None or story["status"] != "published":
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if story["author_id"] == user_id:
        raise HTTPException(status.HTTP_409_CONFLICT, "No puedes denunciar tu propia historia")

    # La IP nunca se guarda, solo su huella.
    ip_key = _key(settings, f"ip:{ip}")
    inserted = session.execute(
        text(
            """
            INSERT INTO story_reports (story_id, reporter_id, reporter_key, ip_key, reason, detail)
            VALUES (:story_id, :reporter_id, :reporter_key, :ip_key, :reason, :detail)
            ON CONFLICT (story_id, reporter_key) DO UPDATE SET reason = 'family', detail = EXCLUDED.detail
            WHERE story_reports.resolved_at IS NULL AND story_reports.reason <> 'family'
                AND EXCLUDED.reason = 'family'
            RETURNING id
            """
        ),
        {
            "story_id": story_id,
            "reporter_id": user_id,
            "reporter_key": _key(settings, f"user:{user_id}") if user_id else ip_key,
            "ip_key": ip_key,
            "reason": payload.reason,
            "detail": (payload.detail or "").strip() or None,
        },
    ).scalar()
    hide = inserted is not None and _must_hide(session, story_id, user_id, payload.reason)
    if hide:
        session.execute(
            text(
                """
                UPDATE stories
                SET status = 'pending_review', published_at = NULL, review_reason = :reason
                WHERE id = :id
                """
            ),
            {"id": story_id, "reason": moderation.REPORTED},
        )
    session.commit()
    if hide:
        return "hidden"
    return "family" if inserted is not None and payload.reason == "family" else None


def open_reports(session: Session, story_ids: list[UUID]) -> dict[UUID, list[dict]]:
    """Las denuncias abiertas de cada historia, de la más antigua a la más nueva."""
    rows = session.execute(
        text(
            """
            SELECT story_id, reason, detail FROM story_reports
            WHERE story_id = ANY(:ids) AND resolved_at IS NULL
            ORDER BY created_at
            """
        ),
        {"ids": story_ids},
    ).mappings()
    found: dict[UUID, list[dict]] = {}
    for row in rows:
        found.setdefault(row["story_id"], []).append({"reason": row["reason"], "detail": row["detail"]})
    return found


def resolve_reports(session: Session, story_id: UUID) -> None:
    """Da por revisadas las denuncias abiertas. No hace commit."""
    session.execute(
        text(
            "UPDATE story_reports SET resolved_at = now(), detail = NULL "
            "WHERE story_id = :id AND resolved_at IS NULL"
        ),
        {"id": story_id},
    )


def _must_hide(session: Session, story_id: UUID, user_id: UUID | None, reason: str) -> bool:
    counts = session.execute(
        text(
            """
            SELECT count(DISTINCT ip_key) FILTER (WHERE resolved_at IS NULL) AS open,
                   count(*) FILTER (WHERE resolved_at IS NOT NULL) AS resolved,
                   count(*) FILTER (WHERE resolved_at > p.newest) AS resolved_with_photos,
                   p.newest AS newest_photo
            FROM (
                SELECT max(created_at) AS newest
                FROM media_assets
                WHERE story_id = :id AND media_type = 'photo'
            ) p
            LEFT JOIN story_reports ON story_id = :id
            GROUP BY p.newest
            """
        ),
        {"id": story_id},
    ).mappings().one()
    if counts["open"] >= moderation.REPORTS_TO_HIDE:
        return True
    if user_id is None:
        return False
    # Con cuenta basta una petición de la familia, salvo que un moderador ya la haya revisado.
    if reason == "family":
        return counts["resolved"] == 0
    # O un aviso grave si hay fotos, que nadie mira antes. Lo revisado antes de
    # la última foto no cuenta: no se vio esa foto.
    return (
        reason in moderation.SERIOUS_WITH_PHOTOS
        and counts["newest_photo"] is not None
        and counts["resolved_with_photos"] == 0
    )


def _key(settings: Settings, value: str) -> str:
    return hmac.new(settings.jwt_secret.encode(), value.encode(), hashlib.sha256).hexdigest()
