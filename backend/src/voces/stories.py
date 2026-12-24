from uuid import UUID, uuid4

from fastapi import HTTPException, status
from sqlalchemy import bindparam, text
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.dialects.postgresql import UUID as PGUUID
from sqlalchemy.orm import Session

from voces import moderation
from voces.config import Settings
from voces.limits import RateLimiter
from voces.schemas import (
    CATEGORIES,
    LICENSES,
    SYMBOL_BY_CATEGORY,
    PlaceIn,
    StoryIn,
    StoryOut,
    StoryPatch,
)

STORY_COLUMNS = """
    s.id, s.number, s.title, s.body, s.transcript, s.narrator_name, s.narrator_relation,
    s.narrator_consent, s.narrator_deceased, s.consent_recorded_at,
    s.category, s.symbol, s.decade_approx, s.original_language, s.license, s.status, s.review_reason,
    s.created_at, s.published_at, s.author_id, u.display_name AS author_name, s.person_id,
    p.id AS place_id, p.name AS place_name, p.place_type, p.description AS place_description,
    ST_Y(p.location::geometry) AS latitude,
    ST_X(p.location::geometry) AS longitude,
    s.consent_by, p.approximate AS place_approximate
"""

# Aparte del tope diario, que cuenta filas: así borrar y volver a crear no lo salta.
CREATIONS = RateLimiter(40, 24 * 60 * 60)


def validate_story(payload: StoryIn) -> None:
    if payload.category not in CATEGORIES:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Categoría no válida")
    if payload.license not in LICENSES:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Licencia no válida")
    if not payload.narrator_consent:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT,
            "Hace falta el consentimiento del narrador o de su familia",
        )
    _reject_junk(payload.title, payload.body, payload.narrator_name)


def _reject_junk(title: str, body: str | None, narrator: str | None) -> None:
    junk = moderation.junk_reason(title, body, narrator)
    if junk:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, junk)


def create_story(session: Session, author_id: UUID, payload: StoryIn, settings: Settings) -> UUID:
    return put_story(session, uuid4(), author_id, payload, settings)


def put_story(session: Session, story_id: UUID, author_id: UUID, payload: StoryIn, settings: Settings) -> UUID:
    """Crea la historia con ese id o reemplaza la que sigue en revisión."""
    save_story(session, story_id, author_id, payload, settings)
    return story_id


def save_story(session: Session, story_id: UUID, author_id: UUID, payload: StoryIn, settings: Settings) -> bool:
    """Como put_story, pero dice si la historia es nueva o ha cambiado de estado."""
    from voces import people

    validate_story(payload)
    # La cuenta se bloquea antes de contar, para que dos envíos a la vez no se salten el tope.
    _lock_account(session, author_id)
    current = _lock_story(session, story_id)
    if current is None:
        _reject_deleted(session, story_id)
        limit_reached = _daily_limit_reached(session, author_id)
        if limit_reached is None:
            CREATIONS.check(str(author_id))
            if _insert_story(session, story_id, author_id, payload):
                people.link_person(session, story_id)
                settle(session, story_id, settings)
                session.commit()
                return True
            # Otra petición con el mismo id ha llegado antes.
            session.rollback()
            _lock_account(session, author_id)
        current = _lock_story(session, story_id)
        if current is None:
            _reject_deleted(session, story_id)
            raise HTTPException(
                status.HTTP_429_TOO_MANY_REQUESTS,
                f"Hoy ya has dejado {limit_reached} historias. "
                "Mañana puedes seguir: esta se queda guardada en tu móvil.",
            )
    if current["author_id"] != author_id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if current["status"] != "pending_review":
        session.commit()
        return False
    _replace_story(session, story_id, author_id, payload)
    people.link_person(session, story_id)
    settle(session, story_id, settings)
    changed = _lock_story(session, story_id)["status"] != current["status"]
    session.commit()
    return changed


def _lock_account(session: Session, user_id: UUID) -> None:
    account = session.execute(
        text("SELECT 1 FROM users WHERE id = :id FOR NO KEY UPDATE"), {"id": user_id}
    ).first()
    if account is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "La cuenta ya no existe")


def _reject_deleted(session: Session, story_id: UUID) -> None:
    if session.execute(text("SELECT 1 FROM deleted_stories WHERE id = :id"), {"id": story_id}).first():
        raise HTTPException(status.HTTP_410_GONE, "Esta historia se borró")


def _lock_story(session: Session, story_id: UUID) -> dict | None:
    row = session.execute(
        text(
            "SELECT author_id, status, review_reason, place_id, person_id "
            "FROM stories WHERE id = :id FOR UPDATE"
        ),
        {"id": story_id},
    ).mappings().first()
    return dict(row) if row else None


def _daily_limit_reached(session: Session, author_id: UUID) -> int | None:
    """El tope de la cuenta si ya lo ha alcanzado en las últimas 24 horas."""
    row = session.execute(
        text(
            """
            SELECT created_at > now() - make_interval(days => :days) AS is_new,
                   (
                       SELECT count(*) FROM stories
                       WHERE author_id = :author_id AND created_at > now() - interval '24 hours'
                   ) AS recent
            FROM users
            WHERE id = :author_id
            """
        ),
        {"author_id": author_id, "days": moderation.NEW_ACCOUNT_DAYS},
    ).mappings().one()
    limit = moderation.NEW_ACCOUNT_PER_DAY if row["is_new"] else moderation.STORIES_PER_DAY
    return limit if row["recent"] >= limit else None


def _place_id(session: Session, author_id: UUID, place: PlaceIn, replacing: UUID | None = None) -> UUID:
    latitude, longitude = place.latitude, place.longitude
    if place.approximate:
        # El punto exacto no se guarda nunca.
        latitude, longitude = round(latitude, 2), round(longitude, 2)
    values = {
        "name": place.name.strip(),
        "place_type": place.place_type,
        "description": place.description,
        "lng": longitude,
        "lat": latitude,
        "approximate": place.approximate,
    }
    # El sitio elegido queda bloqueado para que nadie lo borre antes de usarlo.
    lock = "FOR KEY SHARE" if replacing is None else "FOR UPDATE"
    matches = session.execute(
        text(
            f"""
            SELECT id, created_by IS NOT DISTINCT FROM :author_id AS own,
                   (
                       name = CAST(:name AS text)
                       AND place_type = CAST(:place_type AS text)
                       AND description IS NOT DISTINCT FROM CAST(:description AS text)
                       AND ST_Y(location::geometry) = :lat
                       AND ST_X(location::geometry) = :lng
                   ) AS same
            FROM places
            WHERE lower(btrim(name)) = lower(btrim(CAST(:name AS text)))
              AND ST_DWithin(
                    location,
                    ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
                    30
                  )
              AND approximate = :approximate
              AND (
                    created_by = :author_id
                    OR EXISTS (
                        SELECT 1 FROM stories
                        WHERE stories.place_id = places.id AND stories.status = 'published'
                    )
                  )
            ORDER BY same DESC
            {lock}
            """
        ),
        {**values, "author_id": author_id},
    ).mappings().all()
    if matches and (replacing is None or matches[0]["same"]):
        return matches[0]["id"]
    for match in matches:
        if match["own"] and not _place_used(session, match["id"], replacing):
            session.execute(
                text(
                    """
                    UPDATE places
                    SET name = :name, place_type = :place_type, description = :description,
                        location = ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
                    WHERE id = :id
                    """
                ),
                {**values, "id": match["id"]},
            )
            return match["id"]
    for match in matches:
        if not match["own"]:
            return match["id"]
    return session.execute(
        text(
            """
            INSERT INTO places (name, place_type, description, location, approximate, created_by)
            VALUES (
                :name, :place_type, :description,
                ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
                :approximate, :created_by
            )
            RETURNING id
            """
        ),
        {**values, "created_by": author_id},
    ).scalar_one()


def _place_used(session: Session, place_id: UUID, except_story: UUID) -> bool:
    return (
        session.execute(
            text("SELECT 1 FROM stories WHERE place_id = :place_id AND id <> :story_id LIMIT 1"),
            {"place_id": place_id, "story_id": except_story},
        ).first()
        is not None
    )


def _story_values(payload: StoryIn) -> dict:
    return {
        "narrator_name": payload.narrator_name,
        "narrator_relation": payload.narrator_relation,
        "title": payload.title,
        "body": _blank_to_none(payload.body),
        "transcript": _blank_to_none(payload.transcript),
        "narrator_deceased": payload.narrator_deceased,
        "category": payload.category,
        "symbol": payload.symbol or SYMBOL_BY_CATEGORY[payload.category],
        "decade_approx": payload.decade_approx,
        "original_language": payload.original_language,
        "license": payload.license,
        "consent_by": payload.consent_by,
    }


def _insert_story(session: Session, story_id: UUID, author_id: UUID, payload: StoryIn) -> bool:
    inserted = session.execute(
        text(
            """
            INSERT INTO stories (
                id, place_id, author_id, narrator_name, narrator_relation, title, body,
                transcript, narrator_consent, narrator_deceased, consent_recorded_at,
                category, symbol, decade_approx, original_language, license, consent_by, status
            )
            VALUES (
                :id, :place_id, :author_id, :narrator_name, :narrator_relation, :title, :body,
                :transcript, true, :narrator_deceased, now(),
                :category, :symbol, :decade_approx, :original_language, :license, :consent_by,
                'pending_review'
            )
            ON CONFLICT (id) DO NOTHING
            RETURNING id
            """
        ),
        {
            **_story_values(payload),
            "id": story_id,
            "place_id": _place_id(session, author_id, payload.place),
            "author_id": author_id,
        },
    ).scalar()
    return inserted is not None


def _replace_story(session: Session, story_id: UUID, author_id: UUID, payload: StoryIn) -> None:
    previous = session.execute(
        text("SELECT place_id FROM stories WHERE id = :id"), {"id": story_id}
    ).scalar_one()
    place_id = _place_id(session, author_id, payload.place, replacing=story_id)
    session.execute(
        text(
            """
            UPDATE stories
            SET place_id = :place_id, narrator_name = :narrator_name,
                narrator_relation = :narrator_relation, title = :title, body = :body,
                transcript = :transcript, narrator_consent = true,
                narrator_deceased = :narrator_deceased, consent_recorded_at = now(),
                category = :category, symbol = COALESCE(:symbol, symbol), decade_approx = :decade_approx,
                original_language = :original_language, license = :license, consent_by = :consent_by
            WHERE id = :id
            """
        ),
        {
            **_story_values(payload),
            # Una app antigua no la manda: se queda la que tenía.
            "symbol": payload.symbol,
            "id": story_id,
            "place_id": place_id,
        },
    )
    if previous != place_id:
        # Primero se bloquea: así el borrado ve las historias que otra petición acabe de guardar en él.
        values = {"id": previous}
        session.execute(text("SELECT 1 FROM places WHERE id = :id FOR UPDATE"), values)
        session.execute(
            text(
                """
                DELETE FROM places
                WHERE id = :id
                  AND NOT EXISTS (SELECT 1 FROM stories WHERE place_id = places.id)
                """
            ),
            values,
        )


def settle(session: Session, story_id: UUID, settings: Settings) -> None:
    """Decide si una historia en revisión se publica. No hace commit."""
    row = session.execute(
        text(
            """
            SELECT s.status, s.review_reason, s.title, s.body, s.transcript, s.narrator_name,
                   s.narrator_relation, s.original_language,
                   p.name AS place_name, p.description AS place_description
            FROM stories s
            JOIN places p ON p.id = s.place_id
            WHERE s.id = :id
            FOR UPDATE OF s
            """
        ),
        {"id": story_id},
    ).mappings().first()
    # Lo retirado o denunciado no se vuelve a publicar solo.
    if row is None or row["status"] != "pending_review" or row["review_reason"] in moderation.HELD:
        return
    reason = moderation.hold_reason(
        row["title"],
        row["body"],
        row["transcript"],
        row["narrator_name"],
        row["narrator_relation"],
        row["original_language"],
        row["place_name"],
        row["place_description"],
    )
    if reason is None and not (row["body"] and row["body"].strip()) and not _has_audio(session, story_id):
        reason = moderation.AWAITING_MEDIA
    if reason is None and settings.auto_publish:
        session.execute(
            text(
                """
                UPDATE stories
                SET status = 'published', published_at = now(), review_reason = NULL
                WHERE id = :id
                """
            ),
            {"id": story_id},
        )
    else:
        session.execute(
            text("UPDATE stories SET review_reason = :reason WHERE id = :id"),
            {"id": story_id, "reason": reason},
        )


def _has_audio(session: Session, story_id: UUID) -> bool:
    return (
        session.execute(
            text(
                """
                SELECT 1 FROM media_assets
                WHERE story_id = :id AND media_type = 'audio'
                """
            ),
            {"id": story_id},
        ).first()
        is not None
    )


def fetch_story(session: Session, story_id: UUID) -> dict | None:
    row = session.execute(
        text(
            f"""
            SELECT {STORY_COLUMNS}
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            WHERE s.id = :id
            """
        ),
        {"id": story_id},
    ).mappings().first()
    return dict(row) if row else None


def fetch_map(
    session: Session, west: float, south: float, east: float, north: float, limit: int = 200
) -> list[dict]:
    # Recuadro plano en grados: como geografía, uno de más de 180° de ancho
    # se interpreta por el otro lado del globo y no devuelve nada.
    rows = session.execute(
        text(
            f"""
            SELECT {STORY_COLUMNS}
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            WHERE s.status = 'published'
              AND ST_Intersects(
                    p.location::geometry,
                    ST_MakeEnvelope(:west, :south, :east, :north, 4326)
                  )
            ORDER BY s.published_at DESC
            LIMIT :limit
            """
        ),
        {
            "west": max(west, -180.0),
            "south": max(south, -90.0),
            "east": min(east, 180.0),
            "north": min(north, 90.0),
            "limit": limit,
        },
    ).mappings()
    return [dict(row) for row in rows]


def fetch_nearby(session: Session, lat: float, lng: float, radius_m: float) -> list[dict]:
    rows = session.execute(
        text(
            f"""
            SELECT {STORY_COLUMNS},
                   ST_Distance(p.location, ST_MakePoint(:lng, :lat)::geography) AS distance_m
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            WHERE s.status = 'published'
              AND ST_DWithin(p.location, ST_MakePoint(:lng, :lat)::geography, :radius)
            ORDER BY distance_m
            LIMIT 20
            """
        ),
        {"lat": lat, "lng": lng, "radius": radius_m},
    ).mappings()
    return [dict(row) for row in rows]


def fetch_search(session: Session, q: str, limit: int = 8) -> list[dict]:
    # PostgreSQL no admite el carácter nulo en un texto.
    plain = session.execute(text("SELECT voces_words(:q)"), {"q": q.replace("\x00", " ")}).scalar_one()
    words = plain.lower().split()[:8]
    if not words:
        return []
    rows = session.execute(
        text(
            f"""
            WITH wanted AS (
                SELECT CASE
                    WHEN numnode(to_tsquery('spanish', :query)) > 0 THEN to_tsquery('spanish', :query)
                    ELSE to_tsquery('simple', :last)
                END AS tsq
            )
            SELECT {STORY_COLUMNS}
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            CROSS JOIN wanted
            WHERE s.status = 'published'
              AND (s.search || to_tsvector('spanish', voces_words(p.name))) @@ wanted.tsq
            ORDER BY ts_rank(s.search || to_tsvector('spanish', voces_words(p.name)), wanted.tsq) DESC,
                     s.published_at DESC
            LIMIT :limit
            """
        ),
        {"query": " & ".join(f"{word}:*" for word in words), "last": f"{words[-1]}:*", "limit": limit},
    ).mappings()
    return [dict(row) for row in rows]


def fetch_mine(session: Session, author_id: UUID) -> list[dict]:
    rows = session.execute(
        text(
            f"""
            SELECT {STORY_COLUMNS}
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            WHERE s.author_id = :author_id
            ORDER BY s.created_at DESC
            LIMIT 200
            """
        ),
        {"author_id": author_id},
    ).mappings()
    return [dict(row) for row in rows]


def update_story(
    session: Session, story_id: UUID, author_id: UUID, patch: StoryPatch, settings: Settings
) -> None:
    from voces import people

    _lock_account(session, author_id)
    _lock_story(session, story_id)
    row = fetch_story(session, story_id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if row["author_id"] != author_id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Solo quien la escribió puede corregirla")
    if row["status"] != "pending_review":
        raise HTTPException(status.HTTP_409_CONFLICT, "Solo se corrige una historia en revisión")
    changes = patch.model_dump(exclude_unset=True)
    if "title" in changes:
        title = _blank_to_none(changes["title"])
        if title is None:
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "La historia necesita un título")
        changes["title"] = title
    for column in ("body", "narrator_name", "narrator_relation"):
        if column in changes:
            changes[column] = _blank_to_none(changes[column])
    if not changes:
        return
    merged = {**row, **changes}
    _reject_junk(merged["title"], merged["body"], merged["narrator_name"])
    assignments = ", ".join(f"{column} = :{column}" for column in changes)
    session.execute(
        text(f"UPDATE stories SET {assignments} WHERE id = :id"),
        {**changes, "id": story_id},
    )
    people.link_person(session, story_id)
    settle(session, story_id, settings)
    session.commit()


def withdraw_story(session: Session, story_id: UUID, author_id: UUID) -> None:
    current = _lock_story(session, story_id)
    if current is None or current["author_id"] != author_id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if current["status"] != "published":
        raise HTTPException(status.HTTP_409_CONFLICT, "Solo se retira una historia publicada")
    session.execute(
        text(
            """
            UPDATE stories
            SET status = 'pending_review', published_at = NULL, review_reason = :reason
            WHERE id = :id
            """
        ),
        {"id": story_id, "reason": moderation.WITHDRAWN},
    )
    session.commit()


def restore_story(session: Session, story_id: UUID, author_id: UUID, settings: Settings) -> None:
    current = _lock_story(session, story_id)
    if current is None or current["author_id"] != author_id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    if current["status"] != "pending_review" or current["review_reason"] != moderation.WITHDRAWN:
        raise HTTPException(status.HTTP_409_CONFLICT, "Solo se recupera una historia retirada")
    session.execute(text("UPDATE stories SET review_reason = NULL WHERE id = :id"), {"id": story_id})
    settle(session, story_id, settings)
    session.commit()


def delete_story(session: Session, story_id: UUID, user: dict) -> list[str]:
    """Borra la historia y devuelve las claves de sus ficheros."""
    from voces import people

    # Orden de bloqueo de todo el fichero: cuenta, historia, lugar y personas.
    author_id = session.execute(
        text("SELECT author_id FROM stories WHERE id = :id"), {"id": story_id}
    ).scalar_one_or_none()
    if author_id is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    _lock_account(session, author_id)
    current = _lock_story(session, story_id)
    if current is None or (current["author_id"] != user["id"] and user["role"] != "admin"):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa historia")
    keys = session.execute(
        text("SELECT storage_key FROM media_assets WHERE story_id = :id"), {"id": story_id}
    ).scalars().all()
    session.execute(text("DELETE FROM stories WHERE id = :id"), {"id": story_id})
    session.execute(
        text("INSERT INTO deleted_stories (id) VALUES (:id) ON CONFLICT DO NOTHING"), {"id": story_id}
    )
    values = {"id": current["place_id"]}
    # Primero se bloquea: así el borrado ve las historias que otra petición acabe de guardar en él.
    session.execute(text("SELECT 1 FROM places WHERE id = :id FOR UPDATE"), values)
    session.execute(
        text(
            """
            DELETE FROM places
            WHERE id = :id AND NOT EXISTS (SELECT 1 FROM stories WHERE place_id = places.id)
            """
        ),
        values,
    )
    if current["person_id"] is not None:
        people.drop_orphans(session, [current["person_id"]])
    session.commit()
    return list(keys)


def fetch_review(session: Session) -> list[dict]:
    rows = session.execute(
        text(
            f"""
            SELECT {STORY_COLUMNS}
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            WHERE s.status = 'pending_review'
              AND s.review_reason IS DISTINCT FROM 'awaiting_media'
              AND s.review_reason IS DISTINCT FROM 'withdrawn'
            ORDER BY s.created_at
            LIMIT 200
            """
        )
    ).mappings()
    return [dict(row) for row in rows]


def media_for(session: Session, story_ids: list[UUID]) -> dict[UUID, list[dict]]:
    if not story_ids:
        return {}
    rows = session.execute(
        text(
            """
            SELECT id, story_id, media_type, duration_seconds, processing_status
            FROM media_assets
            WHERE story_id = ANY(:ids)
            ORDER BY created_at
            """
        ).bindparams(bindparam("ids", type_=ARRAY(PGUUID(as_uuid=True)))),
        {"ids": story_ids},
    ).mappings()
    grouped: dict[UUID, list[dict]] = {}
    for row in rows:
        grouped.setdefault(row["story_id"], []).append(dict(row))
    return grouped


def to_story(row: dict, media: list[dict]) -> StoryOut:
    return StoryOut(
        id=row["id"],
        number=row["number"],
        title=row["title"],
        body=row["body"],
        transcript=row["transcript"],
        narrator_name=row["narrator_name"],
        narrator_relation=row["narrator_relation"],
        narrator_consent=row["narrator_consent"],
        narrator_deceased=row["narrator_deceased"],
        consent_recorded_at=row["consent_recorded_at"],
        category=row["category"],
        symbol=row["symbol"],
        decade_approx=row["decade_approx"],
        original_language=row["original_language"],
        license=row["license"],
        consent_by=row["consent_by"],
        status=row["status"],
        review_reason=row["review_reason"],
        created_at=row["created_at"],
        published_at=row["published_at"],
        author_id=row["author_id"],
        author_name=row["author_name"],
        person_id=row["person_id"],
        place={
            "id": row["place_id"],
            "name": row["place_name"],
            "place_type": row["place_type"],
            "description": row["place_description"],
            "latitude": row["latitude"],
            "longitude": row["longitude"],
            "approximate": row["place_approximate"],
        },
        media=[
            {
                "id": item["id"],
                "media_type": item["media_type"],
                "duration_seconds": item["duration_seconds"],
                "processing_status": item["processing_status"],
                "url": f"/api/v1/media/{item['id']}",
            }
            for item in media
        ],
        distance_m=row.get("distance_m"),
    )


def stories_out(session: Session, rows: list[dict]) -> list[StoryOut]:
    grouped = media_for(session, [row["id"] for row in rows])
    return [to_story(row, grouped.get(row["id"], [])) for row in rows]


def can_read(row: dict, user: dict | None) -> bool:
    if row["status"] == "published":
        return True
    if user is None:
        return False
    return user["id"] == row["author_id"] or user["role"] in ("curator", "admin")


def assert_publishable(session: Session, row: dict) -> None:
    if row["status"] != "pending_review":
        raise HTTPException(status.HTTP_409_CONFLICT, "Solo se publica una historia en revisión")
    if row["review_reason"] == moderation.WITHDRAWN:
        raise HTTPException(status.HTTP_409_CONFLICT, "Quien la escribió ha retirado esta historia")
    has_body = bool(row["body"] and row["body"].strip())
    if not has_body and not _has_audio(session, row["id"]):
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT,
            "Hace falta el texto de la historia o un audio",
        )


def _blank_to_none(value: str | None) -> str | None:
    if value is None:
        return None
    stripped = value.strip()
    return stripped or None
