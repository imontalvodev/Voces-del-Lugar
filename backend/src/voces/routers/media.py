from contextlib import contextmanager, suppress
from pathlib import Path
from tempfile import mkstemp
from threading import BoundedSemaphore
from time import time
from typing import Annotated
from uuid import UUID, uuid4

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Response, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from voces import audio, moderation, notify, photo
from voces.config import Settings, get_settings
from voces.db import get_session
from voces.deps import optional_user, require_user
from voces.limits import RateLimiter
from voces.push import Sender
from voces.routers.push import get_sender
from voces.stories import can_read, fetch_story, media_for, settle, to_story

router = APIRouter(tags=["media"])

CHUNK_BYTES = 1024 * 1024
STALE_UPLOAD_SECONDS = 60 * 60
MAX_PHOTOS = 6
MEDIA_TYPES = {
    ".jpg": "image/jpeg",
    ".mp3": "audio/mpeg",
    ".m4a": "audio/mp4",
    ".mp4": "audio/mp4",
    ".aac": "audio/aac",
    ".wav": "audio/wav",
    ".ogg": "audio/ogg",
    ".webm": "audio/webm",
}

upload_limiter = RateLimiter(60, 10 * 60)
_processing = BoundedSemaphore(2)


@contextmanager
def _processing_slot():
    if not _processing.acquire(timeout=20):
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            "Hay mucha gente subiendo archivos. Prueba en un momento.",
        )
    try:
        yield
    finally:
        _processing.release()


@router.post("/stories/{story_id}/audio", status_code=status.HTTP_201_CREATED)
def upload_audio(
    story_id: UUID,
    file: UploadFile,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    sender: Annotated[Sender, Depends(get_sender)],
    background: BackgroundTasks,
):
    # Se comprueba antes de copiar nada y otra vez con la historia bloqueada.
    upload_limiter.check(str(user["id"]))
    _check_admits_audio(session, story_id, user["id"])
    session.rollback()
    temporary = _save_upload(file, settings)
    destination = None
    stored = False
    try:
        with _processing_slot():
            probed = audio.probe(temporary)
        if probed is None:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_CONTENT, "Ese archivo no es un audio que se pueda escuchar"
            )
        suffix, seconds = probed
        size = temporary.stat().st_size

        # La cuenta se bloquea para que dos subidas a la vez no se salten el tope.
        session.execute(text("SELECT 1 FROM users WHERE id = :id FOR NO KEY UPDATE"), {"id": user["id"]})
        session.execute(text("SELECT 1 FROM stories WHERE id = :id FOR UPDATE"), {"id": story_id})
        before = _check_admits_audio(session, story_id, user["id"])
        _check_room(session, settings, user["id"], size, replaced_audio_of=story_id)

        replaced = session.execute(
            text(
                """
                DELETE FROM media_assets
                WHERE story_id = :story_id AND media_type = 'audio'
                RETURNING storage_key
                """
            ),
            {"story_id": story_id},
        ).scalars().all()
        media_id = uuid4()
        storage_key = f"{story_id}/{media_id}{suffix}"
        destination = Path(settings.media_root) / storage_key
        destination.parent.mkdir(parents=True, exist_ok=True)
        temporary.replace(destination)
        session.execute(
            text(
                """
                INSERT INTO media_assets
                    (id, story_id, media_type, storage_key, duration_seconds, size_bytes, processing_status)
                VALUES (:id, :story_id, 'audio', :storage_key, :seconds, :size, 'done')
                """
            ),
            {
                "id": media_id,
                "story_id": story_id,
                "storage_key": storage_key,
                "seconds": seconds,
                "size": size,
            },
        )
        settle(session, story_id, settings)
        session.commit()
        stored = True
    finally:
        temporary.unlink(missing_ok=True)
        if not stored and destination is not None:
            destination.unlink(missing_ok=True)

    for old_key in replaced:
        # Ya está confirmado: si el viejo no se puede borrar, la subida sigue siendo buena.
        with suppress(OSError):
            (Path(settings.media_root) / old_key).unlink(missing_ok=True)
    after = fetch_story(session, story_id)
    if after is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if after["status"] == "published":
        if before["status"] != "published":
            background.add_task(notify.published, sender, story_id, by_moderator=False)
    elif (
        before["review_reason"] == moderation.AWAITING_MEDIA
        and after["status"] == "pending_review"
        and after["review_reason"] is None
    ):
        background.add_task(notify.needs_review, sender, story_id)
    return to_story(after, media_for(session, [story_id]).get(story_id, []))


@router.put("/stories/{story_id}/photos/{photo_id}", status_code=status.HTTP_201_CREATED)
def upload_photo(
    story_id: UUID,
    photo_id: UUID,
    file: UploadFile,
    response: Response,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
):
    # Se comprueba antes de copiar nada y otra vez con la historia bloqueada.
    upload_limiter.check(str(user["id"]))
    row, repeated = _check_admits_photo(session, story_id, photo_id, user["id"])
    if repeated:
        response.status_code = status.HTTP_200_OK
        return to_story(row, media_for(session, [story_id]).get(story_id, []))
    session.rollback()
    temporary = _save_upload(
        file, settings, too_large="La foto pasa de 25 MB", empty="La foto está vacía"
    )
    processed = temporary.with_name(f"{temporary.name}.jpg")
    destination = None
    stored = False
    try:
        with _processing_slot():
            made = photo.make(temporary, processed)
        if made is None:
            raise HTTPException(
                status.HTTP_422_UNPROCESSABLE_CONTENT, "Esa foto no se puede ver o es demasiado grande"
            )
        processed.chmod(0o644)
        size = processed.stat().st_size

        session.execute(text("SELECT 1 FROM users WHERE id = :id FOR NO KEY UPDATE"), {"id": user["id"]})
        session.execute(text("SELECT 1 FROM stories WHERE id = :id FOR UPDATE"), {"id": story_id})
        row, repeated = _check_admits_photo(session, story_id, photo_id, user["id"])
        if repeated:
            response.status_code = status.HTTP_200_OK
            return to_story(row, media_for(session, [story_id]).get(story_id, []))
        _check_room(session, settings, user["id"], size)

        storage_key = f"{story_id}/{uuid4()}.jpg"
        destination = Path(settings.media_root) / storage_key
        destination.parent.mkdir(parents=True, exist_ok=True)
        processed.replace(destination)
        try:
            session.execute(
                text(
                    """
                    INSERT INTO media_assets
                        (id, story_id, media_type, storage_key, size_bytes, processing_status)
                    VALUES (:id, :story_id, 'photo', :storage_key, :size, 'done')
                    """
                ),
                {"id": photo_id, "story_id": story_id, "storage_key": storage_key, "size": size},
            )
        except IntegrityError:
            # Otra cuenta ha usado el mismo identificador a la vez.
            raise HTTPException(status.HTTP_409_CONFLICT, "Esa foto ya está en otra historia")
        session.commit()
        stored = True
    finally:
        temporary.unlink(missing_ok=True)
        processed.unlink(missing_ok=True)
        if not stored and destination is not None:
            destination.unlink(missing_ok=True)

    after = fetch_story(session, story_id)
    if after is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    return to_story(after, media_for(session, [story_id]).get(story_id, []))


@router.delete("/media/{media_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_photo(
    media_id: UUID,
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
):
    missing = HTTPException(status.HTTP_404_NOT_FOUND, "No está ese archivo")
    story_id = session.execute(
        text("SELECT story_id FROM media_assets WHERE id = :id AND media_type = 'photo'"),
        {"id": media_id},
    ).scalar_one_or_none()
    story = None if story_id is None else fetch_story(session, story_id)
    if story is None or (story["author_id"] != user["id"] and user["role"] != "admin"):
        raise missing
    session.execute(text("SELECT 1 FROM users WHERE id = :id FOR NO KEY UPDATE"), {"id": story["author_id"]})
    session.execute(text("SELECT 1 FROM stories WHERE id = :id FOR UPDATE"), {"id": story_id})
    storage_key = session.execute(
        text("DELETE FROM media_assets WHERE id = :id AND media_type = 'photo' RETURNING storage_key"),
        {"id": media_id},
    ).scalar_one_or_none()
    if storage_key is None:
        raise missing
    session.commit()
    with suppress(OSError):
        (Path(settings.media_root) / storage_key).unlink(missing_ok=True)


@router.get("/media/{media_id}")
def download(
    media_id: UUID,
    session: Annotated[Session, Depends(get_session)],
    settings: Annotated[Settings, Depends(get_settings)],
    user: Annotated[dict | None, Depends(optional_user)],
):
    asset = session.execute(
        text(
            """
            SELECT id, story_id, media_type, storage_key
            FROM media_assets WHERE id = :id
            """
        ),
        {"id": media_id},
    ).mappings().first()
    if asset is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está ese archivo")
    story = fetch_story(session, asset["story_id"])
    if story is None or not can_read(story, user):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está ese archivo")
    path = Path(settings.media_root) / asset["storage_key"]
    if not path.is_file():
        raise HTTPException(status.HTTP_404_NOT_FOUND, "El archivo no está en el disco")
    # La descarga puede durar mucho: la conexión a la base se suelta antes de empezar.
    session.close()
    headers = {"X-Content-Type-Options": "nosniff"}
    if asset["media_type"] == "photo":
        if story["status"] == "published":
            headers["Cache-Control"] = "private, max-age=3600"
            headers["Vary"] = "Authorization"
        else:
            headers["Cache-Control"] = "no-store"
    return FileResponse(
        path,
        media_type=MEDIA_TYPES.get(path.suffix.lower(), "application/octet-stream"),
        headers=headers,
    )


def _check_admits_audio(session: Session, story_id: UUID, user_id: UUID) -> dict:
    row = fetch_story(session, story_id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if row["author_id"] != user_id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Solo quien subió la historia puede añadir el audio")
    # Una escrita que se publicó sola puede recibir después su único audio.
    has_audio = any(
        item["media_type"] == "audio" for item in media_for(session, [story_id]).get(story_id, [])
    )
    if row["status"] not in ("draft", "pending_review") and (row["status"] != "published" or has_audio):
        raise HTTPException(status.HTTP_409_CONFLICT, "Esta historia ya no admite audio")
    return row


def _check_admits_photo(
    session: Session, story_id: UUID, photo_id: UUID, user_id: UUID
) -> tuple[dict, bool]:
    """La historia, y si esa foto ya estaba en ella."""
    row = fetch_story(session, story_id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if row["author_id"] != user_id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Solo quien subió la historia puede añadir fotos")
    existing = session.execute(
        text("SELECT story_id, media_type FROM media_assets WHERE id = :id"), {"id": photo_id}
    ).mappings().first()
    if existing is not None:
        if existing["story_id"] == story_id and existing["media_type"] == "photo":
            return row, True
        raise HTTPException(status.HTTP_409_CONFLICT, "Esa foto ya está en otra historia")
    if row["status"] not in ("draft", "pending_review", "published"):
        raise HTTPException(status.HTTP_409_CONFLICT, "Esta historia ya no admite fotos")
    photos = sum(
        item["media_type"] == "photo" for item in media_for(session, [story_id]).get(story_id, [])
    )
    if photos >= MAX_PHOTOS:
        raise HTTPException(status.HTTP_409_CONFLICT, f"Una historia admite {MAX_PHOTOS} fotos")
    return row, False


def _check_room(
    session: Session,
    settings: Settings,
    author_id: UUID,
    size: int,
    replaced_audio_of: UUID | None = None,
) -> None:
    """Tope de la cuenta; el audio que se va a reemplazar no cuenta."""
    used = session.execute(
        text(
            """
            SELECT COALESCE(SUM(m.size_bytes), 0)
            FROM media_assets m
            JOIN stories s ON s.id = m.story_id
            WHERE s.author_id = :author_id
              AND NOT (m.media_type = 'audio' AND m.story_id IS NOT DISTINCT FROM :story_id)
            """
        ),
        {"author_id": author_id, "story_id": replaced_audio_of},
    ).scalar_one()
    if used + size > settings.max_user_bytes:
        raise HTTPException(
            status.HTTP_413_CONTENT_TOO_LARGE, "Has llegado al espacio máximo de tu cuenta"
        )


def _remove_stale_uploads(root: Path) -> None:
    """Borra los temporales que dejó un proceso muerto a media subida."""
    limit = time() - STALE_UPLOAD_SECONDS
    for leftover in root.glob(".subida-*"):
        with suppress(OSError):
            if leftover.stat().st_mtime < limit:
                leftover.unlink()


def _save_upload(
    file: UploadFile,
    settings: Settings,
    too_large: str = "El audio pasa de 25 MB",
    empty: str = "El audio está vacío",
) -> Path:
    """Copia la subida por trozos a un temporal dentro de media_root."""
    root = Path(settings.media_root)
    root.mkdir(parents=True, exist_ok=True)
    _remove_stale_uploads(root)
    descriptor, name = mkstemp(dir=root, prefix=".subida-")
    temporary = Path(name)
    complete = False
    try:
        size = 0
        with open(descriptor, "wb") as target:
            while chunk := file.file.read(CHUNK_BYTES):
                size += len(chunk)
                if size > settings.max_audio_bytes:
                    raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, too_large)
                target.write(chunk)
        if size == 0:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, empty)
        # mkstemp lo deja solo para su dueño.
        temporary.chmod(0o644)
        complete = True
    finally:
        if not complete:
            temporary.unlink(missing_ok=True)
    return temporary
