from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, status
from sqlalchemy import text
from sqlalchemy.orm import Session

from voces import moderation, notify
from voces.config import Settings, get_settings
from voces.db import get_session
from voces.deps import optional_user_id, require_user
from voces.deps import load_user
from voces.push import Sender
from voces.routers.push import get_sender
from voces.schemas import StoryIn, StoryOut, StoryPatch
from voces.stories import (
    assert_publishable,
    can_read,
    create_story,
    fetch_map,
    fetch_mine,
    fetch_nearby,
    fetch_review,
    fetch_story,
    save_story,
    stories_out,
    to_story,
    update_story,
    media_for,
)

router = APIRouter(prefix="/stories", tags=["stories"])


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
    return stories_out(session, fetch_review(session))


@router.get("/{story_id}", response_model=StoryOut)
def detail(
    story_id: UUID,
    session: Annotated[Session, Depends(get_session)],
    user_id: Annotated[UUID | None, Depends(optional_user_id)],
) -> StoryOut:
    row = fetch_story(session, story_id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    user = load_user(session, user_id) if user_id else None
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
    row = fetch_story(session, story_id)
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
    row = fetch_story(session, story_id)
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
    row = fetch_story(session, story_id)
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
    return to_story(fetch_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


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
    _move_story(
        session,
        story_id,
        "UPDATE stories SET status = 'rejected' WHERE id = :id AND status = 'pending_review'",
        "Solo se rechaza una historia en revisión",
    )
    background.add_task(notify.rejected, sender, story_id)
    return to_story(fetch_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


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
    return to_story(fetch_story(session, story_id), media_for(session, [story_id]).get(story_id, []))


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
