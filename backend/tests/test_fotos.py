"""Las fotos de una historia: se limpian al subirlas, no se cuelan otras cosas
y desaparecen cuando tienen que desaparecer."""

import io
import struct
import time
import zlib
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from conftest import auth, register, story, wav
from voces.config import get_settings
from voces.main import app


def _image(kind: str = "JPEG", size=(80, 60), mode: str = "RGB", color=(120, 60, 30), **options) -> bytes:
    out = io.BytesIO()
    Image.new(mode, size, color).save(out, kind, **options)
    return out.getvalue()


def _bomb(side: int = 60000) -> bytes:
    """Un PNG de pocos bytes que dice medir una barbaridad."""

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", side, side, 8, 2, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(bytes(1000)))
        + chunk(b"IEND", b"")
    )


def _create(client: TestClient, token: str, **changes) -> dict:
    response = client.post("/api/v1/stories", json=story(**changes), headers=auth(token))
    assert response.status_code == 201, response.text
    return response.json()


def _upload(client: TestClient, token: str, story_id, photo_id=None, content: bytes | None = None,
            name="foto.jpg", kind="image/jpeg"):
    return client.put(
        f"/api/v1/stories/{story_id}/photos/{photo_id or uuid4()}",
        headers=auth(token),
        files={"file": (name, _image() if content is None else content, kind)},
    )


def _audio(client: TestClient, token: str, story_id):
    return client.post(
        f"/api/v1/stories/{story_id}/audio",
        headers=auth(token),
        files={"file": ("voz.wav", wav(), "audio/wav")},
    )


def _photos(body: dict) -> list[dict]:
    return [item for item in body["media"] if item["media_type"] == "photo"]


def _path(story_id, photo_id) -> Path:
    root = app.dependency_overrides.get(get_settings, get_settings)().media_root
    return Path(root) / str(story_id) / f"{photo_id}.jpg"


def _served(client: TestClient, token: str, response) -> bytes:
    assert response.status_code == 201, response.text
    [photo] = _photos(response.json())
    download = client.get(photo["url"], headers=auth(token))
    assert download.status_code == 200, download.text
    assert download.headers["content-type"] == "image/jpeg"
    return download.content


# --- Lo que se guarda ---


def test_una_foto_grande_se_guarda_en_jpeg_reducida(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)

    data = _served(client, token, _upload(client, token, created["id"], content=_image(size=(3200, 2000))))

    with Image.open(io.BytesIO(data)) as image:
        assert image.format == "JPEG"
        assert image.size == (1600, 1000)


def test_se_endereza_y_no_quedan_metadatos(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    exif = Image.Exif()
    exif[0x0112] = 6
    exif[0x010F] = "CamaraSecreta"
    exif[0x8825] = {1: "N", 2: (40.0, 25.0, 0.0), 3: "W", 4: (3.0, 42.0, 0.0)}
    original = _image(size=(200, 100), exif=exif)
    assert b"CamaraSecreta" in original

    data = _served(client, token, _upload(client, token, created["id"], content=original))

    assert b"Exif" not in data
    assert b"CamaraSecreta" not in data
    with Image.open(io.BytesIO(data)) as image:
        assert image.size == (100, 200)
        assert dict(image.getexif()) == {}
        assert "icc_profile" not in image.info


def test_un_png_transparente_queda_sobre_blanco(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    content = _image("PNG", mode="RGBA", color=(0, 0, 0, 0))

    response = _upload(client, token, created["id"], content=content, name="foto.png", kind="image/png")

    with Image.open(io.BytesIO(_served(client, token, response))) as image:
        assert image.format == "JPEG"
        assert all(channel > 245 for channel in image.convert("RGB").getpixel((10, 10)))


def test_un_webp_vale(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)

    response = _upload(
        client, token, created["id"], content=_image("WEBP"), name="foto.webp", kind="image/webp"
    )

    with Image.open(io.BytesIO(_served(client, token, response))) as image:
        assert image.format == "JPEG"


@pytest.mark.parametrize(
    "content",
    [b"esto no es una foto", _image(size=(800, 600))[:300], _image("GIF")],
    ids=["texto", "jpeg-cortado", "gif"],
)
def test_lo_que_no_es_una_foto_no_se_guarda(client: TestClient, content: bytes):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    photo_id = uuid4()

    response = _upload(client, token, created["id"], photo_id, content=content)

    assert response.status_code == 422, response.text
    assert not _path(created["id"], photo_id).exists()
    read = client.get(f"/api/v1/stories/{created['id']}", headers=auth(token)).json()
    assert _photos(read) == []


def test_una_bomba_de_descompresion_se_rechaza_pronto(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    started = time.monotonic()

    response = _upload(client, token, created["id"], content=_bomb(), name="foto.png", kind="image/png")

    assert response.status_code == 422, response.text
    assert time.monotonic() - started < 10


# --- Quién y cuántas ---


def test_repetir_el_envio_no_duplica(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    photo_id = uuid4()

    first = _upload(client, token, created["id"], photo_id)
    again = _upload(client, token, created["id"], photo_id)

    assert (first.status_code, again.status_code) == (201, 200), again.text
    assert len(_photos(again.json())) == 1


def test_una_historia_admite_seis_fotos(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    for _ in range(6):
        assert _upload(client, token, created["id"]).status_code == 201

    assert _upload(client, token, created["id"]).status_code == 409


def test_solo_el_autor_sube_fotos(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    created = _create(client, ana)

    assert _upload(client, luis, created["id"]).status_code == 403
    assert _upload(client, admin, created["id"]).status_code == 403


def test_la_foto_de_una_pendiente_no_la_ve_cualquiera(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    created = _create(client, ana)
    [photo] = _photos(_upload(client, ana, created["id"]).json())

    assert client.get(photo["url"]).status_code == 404
    assert client.get(photo["url"], headers=auth(luis)).status_code == 404
    assert client.get(photo["url"], headers=auth(ana)).status_code == 200


def test_el_autor_quita_una_foto_y_nadie_mas(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    created = _create(client, ana)
    photo_id = uuid4()
    [photo] = _photos(_upload(client, ana, created["id"], photo_id).json())
    path = _path(created["id"], photo_id)
    assert path.is_file()

    assert client.delete(photo["url"], headers=auth(luis)).status_code == 404
    assert path.is_file()
    assert client.delete(photo["url"], headers=auth(ana)).status_code == 204
    assert not path.exists()
    assert client.get(photo["url"], headers=auth(ana)).status_code == 404


def test_un_audio_no_se_borra_como_una_foto(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    [audio] = _audio(client, token, created["id"]).json()["media"]

    assert client.delete(audio["url"], headers=auth(token)).status_code == 404
    assert client.get(audio["url"], headers=auth(token)).status_code == 200


# --- Con el resto de la historia ---


def test_una_publicada_con_fotos_admite_su_primer_audio(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    created = _create(auto_client, token)
    assert created["status"] == "published"
    assert _upload(auto_client, token, created["id"]).status_code == 201

    response = _audio(auto_client, token, created["id"])

    assert response.status_code == 201, response.text
    assert sorted(item["media_type"] for item in response.json()["media"]) == ["audio", "photo"]


def test_cambiar_el_audio_conserva_las_fotos(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    photo_id = uuid4()
    assert _upload(client, token, created["id"], photo_id).status_code == 201
    assert _audio(client, token, created["id"]).status_code == 201

    after = _audio(client, token, created["id"]).json()

    assert sorted(item["media_type"] for item in after["media"]) == ["audio", "photo"]
    assert _path(created["id"], photo_id).is_file()


def test_borrar_la_historia_se_lleva_las_fotos(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token)
    photo_id = uuid4()
    assert _upload(client, token, created["id"], photo_id).status_code == 201

    assert client.delete(f"/api/v1/stories/{created['id']}", headers=auth(token)).status_code == 204

    assert not _path(created["id"], photo_id).exists()


def test_borrar_la_cuenta_se_lleva_las_fotos(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    created = _create(client, ana)
    photo_id = uuid4()
    assert _upload(client, ana, created["id"], photo_id).status_code == 201

    response = client.post(
        "/api/v1/auth/me/delete", json={"password": "una-clave-larga"}, headers=auth(ana)
    )

    assert response.status_code == 204, response.text
    assert not _path(created["id"], photo_id).exists()


@pytest.mark.parametrize(
    ("photos", "account", "hidden"),
    [(True, True, True), (False, True, False), (True, False, False)],
    ids=["con-fotos-y-cuenta", "sin-fotos", "sin-cuenta"],
)
def test_una_denuncia_grave_esconde_al_momento_solo_si_hay_fotos_y_cuenta(
    auto_client: TestClient, photos: bool, account: bool, hidden: bool
):
    register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    luis = register(auto_client, "luis@example.com", "Luis")
    created = _create(auto_client, ana)
    assert created["status"] == "published"
    if photos:
        assert _upload(auto_client, ana, created["id"]).status_code == 201

    response = auto_client.post(
        f"/api/v1/stories/{created['id']}/report",
        json={"reason": "offensive"},
        headers=auth(luis) if account else {},
    )

    assert response.status_code == 204, response.text
    seen = auto_client.get(f"/api/v1/stories/{created['id']}")
    assert seen.status_code == (404 if hidden else 200)
