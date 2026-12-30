from uuid import UUID

from sqlalchemy import bindparam, text
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.dialects.postgresql import UUID as PGUUID
from sqlalchemy.orm import Session

from voces.stories import STORY_COLUMNS


def link_person(session: Session, story_id: UUID) -> None:
    """Enlaza la historia con la persona que la contó. El que llama bloquea usuario e historia."""
    story = session.execute(
        text(
            """
            SELECT author_id, person_id, btrim(narrator_name) AS name,
                   btrim(coalesce(narrator_relation, '')) AS relation
            FROM stories WHERE id = :id
            """
        ),
        {"id": story_id},
    ).mappings().one()
    person_id = None
    if story["name"]:
        person_id = session.execute(
            text(
                """
                INSERT INTO people (created_by, name, relation)
                VALUES (:author_id, :name, :relation)
                ON CONFLICT (created_by, lower(name), lower(relation)) WHERE created_by IS NOT NULL
                DO UPDATE SET name = people.name
                RETURNING id
                """
            ),
            {"author_id": story["author_id"], "name": story["name"], "relation": story["relation"]},
        ).scalar_one()
    if person_id == story["person_id"]:
        return
    session.execute(
        text("UPDATE stories SET person_id = :person_id WHERE id = :id"),
        {"person_id": person_id, "id": story_id},
    )
    if story["person_id"] is not None:
        drop_orphans(session, [story["person_id"]])


def drop_orphans(session: Session, ids: list[UUID]) -> None:
    if not ids:
        return
    values = {"ids": ids}
    ids_param = bindparam("ids", type_=ARRAY(PGUUID(as_uuid=True)))
    # Primero se bloquea: así el borrado ve las historias que otra petición acabe de enlazar.
    session.execute(
        text("SELECT 1 FROM people WHERE id = ANY(:ids) ORDER BY id FOR UPDATE").bindparams(ids_param),
        values,
    )
    session.execute(
        text(
            """
            DELETE FROM people
            WHERE id = ANY(:ids) AND NOT EXISTS (SELECT 1 FROM stories WHERE person_id = people.id)
            """
        ).bindparams(ids_param),
        values,
    )


def fetch_person(session: Session, person_id: UUID, user: dict | None) -> tuple[dict, list[dict]] | None:
    person = session.execute(
        text("SELECT id, name, relation FROM people WHERE id = :id"), {"id": person_id}
    ).mappings().first()
    if person is None:
        return None
    rows = session.execute(
        text(
            f"""
            SELECT {STORY_COLUMNS}
            FROM stories s
            JOIN places p ON p.id = s.place_id
            JOIN users u ON u.id = s.author_id
            WHERE s.person_id = :id
              AND (s.status = 'published' OR s.author_id = CAST(:viewer AS uuid))
            ORDER BY coalesce(s.published_at, s.created_at) DESC
            LIMIT 200
            """
        ),
        {"id": person_id, "viewer": user["id"] if user else None},
    ).mappings()
    stories = [dict(row) for row in rows]
    if not stories:
        return None
    return dict(person), stories


def fetch_known(session: Session, author_id: UUID) -> list[dict]:
    rows = session.execute(
        text(
            """
            SELECT pe.id, pe.name, pe.relation,
                   bool_or(s.narrator_deceased) AS deceased, count(*) AS stories
            FROM people pe
            JOIN stories s ON s.person_id = pe.id
            WHERE pe.created_by = :author_id AND s.author_id = :author_id
            GROUP BY pe.id
            ORDER BY count(*) DESC, max(s.created_at) DESC
            LIMIT 30
            """
        ),
        {"author_id": author_id},
    ).mappings()
    return [dict(row) for row in rows]
