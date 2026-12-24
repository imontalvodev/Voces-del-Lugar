from contextlib import suppress
from pathlib import Path
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials
from sqlalchemy import text
from sqlalchemy.orm import Session

from voces import moderation, notify, reports
from voces.config import Settings, get_settings
from voces.db import get_session
from voces.deps import bearer, optional_user, require_user
from voces.limits import RateLimiter, client_ip
from voces.push import Sender
from voces.routers.push import get_sender
from voces.schemas import ReportIn, ReportOut, StoryIn, StoryOut, StoryPatch
from voces.stories import (
    assert_publishable,
    can_read,
    create_story,
    delete_story,
    fetch_map,
    fetch_mine,
    fetch_nearby,
    fetch_review,
    fetch_search,
    fetch_story,
    restore_story,
    save_story,
    stories_out,
    to_story,
    update_story,
    media_for,
    withdraw_story,
)

router = APIRouter(prefix="/stories", tags=["stories"])
report_limiter = RateLimiter(10, 3600)
search_limiter = RateLimiter(120, 60)


@router.get("/search", response_model=list[StoryOut])
def search_stories(
    q: str,
    request: Request,
    session: Annotated[Session, Depends(get_session)],
) -> list[StoryOut]:
    search_limiter.check(client_ip(request))
    if not 2 <= len(q.strip()) <= 80:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Escribe entre 2 y 80 caracteres")
    return stories_out(session, fetch_search(session, q.strip()))


@router.get("/map", response_model=list[StoryOut])
def map_stories(
    west: float,
    south: float,
    east: float,
    north: float,
    session: Annotated[Session, Depends(get_session)],
    limit: int = 200,
) -> list[StoryOut]:
    if west >= east or south >= north:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "El recuadro no es válido")
    if not 1 <= limit <= 1000:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "El límite tiene que estar entre 1 y 1000")
    return stories_out(session, fetch_map(session, west, south, east, north, limit))


@router.get("/nearby", response_model=list[StoryOut])
def nearby_stories(
    lat: float,
    lng: float,
    session: Annotated[Session, Depends(get_session)],
    radius_m: float = 5000,
) -> list[StoryOut]:
    if not -90 <= lat <= 90 or not -180 <= lng <= 180:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Coordenadas no válidas")
    if not 1 <= radius_m <= 50000:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "El radio tiene que estar entre 1 y 50000 m")
    return stories_out(session, fetch_nearby(session, lat, lng, radius_m))


@router.get("/mine", response_model=list[StoryOut])
def mine(
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
) -> list[StoryOut]:
    return stories_out(session, fetch_mine(session, user["id"]))


@router.get("/review", response_model=list[StoryOut])
def review(
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
) -> list[StoryOut]:
    _require_moderator(user)
    stories = stories_out(session, fetch_review(session))
    found = reports.open_reports(session, [story.id for story in stories])
    for story in stories:
        story.reports = [ReportOut(**report) for report in found.get(story.id, [])]
    return stories


@router.get("/{story_id}", response_model=StoryOut)
def detail(
    story_id: UUID,
    session: Annotated[Session, Depends(get_session)],
    user: Annotated[dict | None, Depends(optional_user)],
) -> StoryOut:
    row = _require_story(session, story_id)
    if not can_read(row, user):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    return to_story(row, media_for(session, [row["id"]]).get(row["id"], []))


@router.post("", response_model=StoryOut, status_code=status.HTTP_201_CREATED)
def create(
    payload: StoryIn,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
) -> StoryOut:
    story_id = create_story(session, user["id"], payload, settings)
    row = _require_story(session, story_id)
    _announce(row, sender, background)
    return to_story(row, [])


@router.put("/{story_id}", response_model=StoryOut)
def put(
    story_id: UUID,
    payload: StoryIn,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
) -> StoryOut:
    changed = save_story(session, story_id, user["id"], payload, settings)
    row = _require_story(session, story_id)
    if changed:
        _announce(row, sender, background)
    return to_story(row, media_for(session, [story_id]).get(story_id, []))


@router.patch("/{story_id}", response_model=StoryOut)
def update(
    story_id: UUID,
    payload: StoryPatch,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
) -> StoryOut:
    update_story(session, story_id, user["id"], payload, settings)
    row = _require_story(session, story_id)
    # Solo se corrige lo que está en revisión: si sale publicada, es de ahora.
    if row["status"] == "published":
        _announce(row, sender, background)
    return to_story(row, media_for(session, [story_id]).get(story_id, []))


@router.post("/{story_id}/publish", response_model=StoryOut)
def publish(
    story_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
) -> StoryOut:
    _require_moderator(user)
    # Se bloquea antes de comprobar, para que no cambie entre la comprobación y la publicación.
    session.execute(text("SELECT 1 FROM stories WHERE id = :id FOR UPDATE"), {"id": story_id})
    row = _require_story(session, story_id)
    assert_publishable(session, row)
    reports.resolve_reports(session, story_id)
    _move_story(
        session,
        story_id,
        """
        UPDATE stories
        SET status = 'published', published_at = now(), review_reason = NULL
        WHERE id = :id AND status = 'pending_review'
        """,
        "Solo se publica una historia en revisión",
    )
    background.add_task(notify.published, sender, story_id, by_moderator=True)
    return to_story(_require_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


@router.post("/{story_id}/reject", response_model=StoryOut)
def reject(
    story_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
) -> StoryOut:
    _require_moderator(user)
    row = _require_story(session, story_id)
    if row["status"] != "pending_review":
        raise HTTPException(status.HTTP_409_CONFLICT, "Solo se rechaza una historia en revisión")
    if row["review_reason"] == moderation.WITHDRAWN:
        raise HTTPException(status.HTTP_409_CONFLICT, "Quien la contó la ha retirado")
    _move_story(
        session,
        story_id,
        "UPDATE stories SET status = 'rejected' WHERE id = :id AND status = 'pending_review'",
        "Solo se rechaza una historia en revisión",
    )
    background.add_task(notify.rejected, sender, story_id)
    return to_story(_require_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


@router.post("/{story_id}/unpublish", response_model=StoryOut)
def unpublish(
    story_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
) -> StoryOut:
    _require_moderator(user)
    row = _require_story(session, story_id)
    if row["status"] != "published":
        raise HTTPException(status.HTTP_409_CONFLICT, "Solo se retira una historia publicada")
    _move_story(
        session,
        story_id,
        """
        UPDATE stories
        SET status = 'pending_review', published_at = NULL, review_reason = 'unpublished'
        WHERE id = :id AND status = 'published'
        """,
        "Solo se retira una historia publicada",
    )
    return to_story(_require_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


@router.post("/{story_id}/withdraw", response_model=StoryOut)
def withdraw(
    story_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
) -> StoryOut:
    withdraw_story(session, story_id, user["id"])
    return to_story(_require_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


@router.post("/{story_id}/restore", response_model=StoryOut)
def restore(
    story_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
) -> StoryOut:
    restore_story(session, story_id, user["id"], settings)
    row = _require_story(session, story_id)
    if row["status"] != "published":
        _announce(row, sender, background)
    return to_story(row, media_for(session, [story_id]).get(story_id, []))


@router.delete("/{story_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete(
    story_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> None:
    keys = delete_story(session, story_id, user)
    root = Path(settings.media_root)
    # Ya está confirmado: un fichero que no se pueda borrar no deshace el borrado.
    for key in keys:
        with suppress(OSError):
            (root / key).unlink(missing_ok=True)
    with suppress(OSError):
        (root / str(story_id)).rmdir()


@router.post("/{story_id}/report", status_code=status.HTTP_204_NO_CONTENT)
def report(
    story_id: UUID,
    payload: ReportIn,
    request: Request,
    user: Annotated[dict | None, Depends(optional_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
) -> None:
    ip = client_ip(request)
    report_limiter.check(ip)
    if credentials is not None and user is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Sesión no válida")
    outcome = reports.report_story(
        session,
        story_id,
        user_id=user["id"] if user else None,
        ip=ip,
        payload=payload,
        settings=settings,
    )
    if outcome == "hidden":
        background.add_task(notify.hidden, sender, story_id)
    elif outcome == "family":
        background.add_task(notify.family_request, sender, story_id)


def _announce(row: dict, sender: Sender, background: BackgroundTasks) -> None:
    if row["status"] == "published":
        background.add_task(notify.published, sender, row["id"], by_moderator=False)
    elif row["review_reason"] != moderation.AWAITING_MEDIA:
        background.add_task(notify.needs_review, sender, row["id"])


def _move_story(session: Session, story_id: UUID, statement: str, conflict: str) -> None:
    if session.execute(text(statement), {"id": story_id}).rowcount == 0:
        raise HTTPException(status.HTTP_409_CONFLICT, conflict)
    session.commit()


def _require_moderator(user: dict) -> None:
    if user["role"] not in ("curator", "admin"):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Solo un moderador puede publicar o rechazar")


def _require_story(session: Session, story_id: UUID) -> dict:
    row = fetch_story(session, story_id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    return row
