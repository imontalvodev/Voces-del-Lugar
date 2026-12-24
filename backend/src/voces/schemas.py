from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, EmailStr, Field, field_validator


LICENSES = ("CC-BY-SA-4.0", "CC-BY-4.0", "CC0-1.0")
CATEGORIES = ("anecdota", "leyenda", "oficio", "tradicion", "evento", "otro")
PLACE_TYPES = ("barrio", "pueblo", "edificio", "paraje", "otro")


class RegisterIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8)
    display_name: str = Field(min_length=1, max_length=80)

    @field_validator("password")
    @classmethod
    def password_fits(cls, value: str) -> str:
        if len(value.encode("utf-8")) > 72:
            raise ValueError("La contraseña es demasiado larga")
        return value


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(max_length=200)


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"


class UserOut(BaseModel):
    id: UUID
    email: EmailStr
    display_name: str
    role: str
    preferred_lang: str


class PlaceIn(BaseModel):
    name: str = Field(min_length=1, max_length=160)
    place_type: Literal[PLACE_TYPES] = "otro"
    description: str | None = Field(default=None, max_length=2000)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)


class StoryIn(BaseModel):
    title: str = Field(min_length=1, max_length=180)
    body: str | None = Field(default=None, max_length=20000)
    transcript: str | None = Field(default=None, max_length=100000)
    narrator_name: str | None = Field(default=None, max_length=160)
    narrator_relation: str | None = Field(default=None, max_length=80)
    narrator_consent: bool
    narrator_deceased: bool = False
    category: str = "anecdota"
    decade_approx: int | None = Field(default=None, ge=1800, le=2100)
    original_language: str = Field(default="es", max_length=35)
    license: str = "CC-BY-SA-4.0"
    place: PlaceIn


class PlaceOut(BaseModel):
    id: UUID
    name: str
    place_type: str
    description: str | None
    latitude: float
    longitude: float


class MediaOut(BaseModel):
    id: UUID
    media_type: str
    duration_seconds: int | None
    processing_status: str
    url: str


class StoryOut(BaseModel):
    id: UUID
    number: int
    title: str
    body: str | None
    transcript: str | None
    narrator_name: str | None
    narrator_relation: str | None
    narrator_consent: bool
    narrator_deceased: bool
    consent_recorded_at: datetime | None
    category: str
    decade_approx: int | None
    original_language: str
    license: str
    status: str
    review_reason: str | None = None
    created_at: datetime
    published_at: datetime | None
    author_id: UUID
    author_name: str
    place: PlaceOut
    media: list[MediaOut]
    distance_m: float | None = None


class StoryPatch(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=180)
    body: str | None = Field(default=None, max_length=20000)
    narrator_name: str | None = Field(default=None, max_length=160)
    narrator_relation: str | None = Field(default=None, max_length=80)


class PlaceHit(BaseModel):
    label: str
    latitude: float
    longitude: float
    kind: str | None = None
