from datetime import datetime
from typing import Annotated, Literal
from uuid import UUID

from pydantic import AfterValidator, BaseModel, EmailStr, Field


LICENSES = ("CC-BY-SA-4.0", "CC-BY-4.0", "CC0-1.0")
CATEGORIES = ("anecdota", "leyenda", "oficio", "tradicion", "evento", "otro")
# La cosa con la que se ve cada historia en el mapa. La app dibuja las mismas.
SYMBOLS = (
    "pan", "taza", "cantaro", "pez", "bombilla", "vela", "farolillo", "luna",
    "campana", "reloj", "radio", "guitarra", "balon", "bici", "tren", "barco",
    "llave", "tijeras", "sombrero", "carta", "libro", "camara", "arbol", "flor",
)  # fmt: skip
SYMBOL_BY_CATEGORY = {
    "anecdota": "taza",
    "leyenda": "luna",
    "oficio": "tijeras",
    "tradicion": "farolillo",
    "evento": "campana",
    "otro": "libro",
}
REPORT_REASONS = ("family", "false", "offensive", "personal_data", "spam", "other")
PLACE_TYPES = ("barrio", "pueblo", "edificio", "paraje", "otro")


def password_fits(value: str) -> str:
    if len(value.encode("utf-8")) > 72:
        raise ValueError("La contraseña es demasiado larga")
    return value


Password = Annotated[str, Field(min_length=8), AfterValidator(password_fits)]


class RegisterIn(BaseModel):
    email: EmailStr
    password: Password
    display_name: str = Field(min_length=1, max_length=80)


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(max_length=200)


class ForgotIn(BaseModel):
    email: EmailStr


class ResetIn(BaseModel):
    email: EmailStr
    code: str = Field(max_length=20)
    password: Password


class DeleteAccountIn(BaseModel):
    password: str = Field(max_length=200)
    keep_stories: bool = False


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
    approximate: bool = False


class StoryIn(BaseModel):
    title: str = Field(min_length=1, max_length=180)
    body: str | None = Field(default=None, max_length=20000)
    transcript: str | None = Field(default=None, max_length=100000)
    narrator_name: str | None = Field(default=None, max_length=160)
    narrator_relation: str | None = Field(default=None, max_length=80)
    narrator_consent: bool
    consent_by: Literal["self", "narrator", "family"] | None = None
    narrator_deceased: bool = False
    category: str = "anecdota"
    # Sin ella, la que toca por tipo: hay versiones de la app que no la mandan.
    symbol: Literal[SYMBOLS] | None = None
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
    approximate: bool


class MediaOut(BaseModel):
    id: UUID
    media_type: str
    duration_seconds: int | None
    processing_status: str
    url: str


class ReportOut(BaseModel):
    reason: str
    detail: str | None = None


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
    consent_by: str | None = None
    category: str
    symbol: str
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
    # Solo en la cola de revisión: por qué han avisado.
    reports: list[ReportOut] = []
    person_id: UUID | None = None


class PersonOut(BaseModel):
    id: UUID
    name: str
    relation: str | None
    deceased: bool
    stories: list[StoryOut]


class KnownPersonOut(BaseModel):
    id: UUID
    name: str
    relation: str | None
    deceased: bool
    stories: int


class StoryPatch(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=180)
    body: str | None = Field(default=None, max_length=20000)
    narrator_name: str | None = Field(default=None, max_length=160)
    narrator_relation: str | None = Field(default=None, max_length=80)


class ReportIn(BaseModel):
    reason: Literal[REPORT_REASONS]
    detail: str | None = Field(default=None, max_length=1000)


class PlaceHit(BaseModel):
    label: str
    latitude: float
    longitude: float
    kind: str | None = None
