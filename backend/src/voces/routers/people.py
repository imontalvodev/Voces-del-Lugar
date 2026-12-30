from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from voces.db import get_session
from voces.deps import optional_user, require_user
from voces.people import fetch_known, fetch_person
from voces.schemas import KnownPersonOut, PersonOut
from voces.stories import stories_out

router = APIRouter(prefix="/people", tags=["people"])


@router.get("/known", response_model=list[KnownPersonOut])
def known_people(
    user: Annotated[dict, Depends(require_user)],
    session: Annotated[Session, Depends(get_session)],
) -> list[KnownPersonOut]:
    return [
        KnownPersonOut(**{**row, "relation": row["relation"] or None})
        for row in fetch_known(session, user["id"])
    ]


@router.get("/{person_id}", response_model=PersonOut)
def get_person(
    person_id: UUID,
    user: Annotated[dict | None, Depends(optional_user)],
    session: Annotated[Session, Depends(get_session)],
) -> PersonOut:
    found = fetch_person(session, person_id, user)
    if found is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No está esa persona")
    person, rows = found
    return PersonOut(
        id=person["id"],
        name=person["name"],
        relation=person["relation"] or None,
        deceased=any(row["narrator_deceased"] for row in rows),
        stories=stories_out(session, rows),
    )
