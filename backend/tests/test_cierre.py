"""Lo que no puede volver a pasar: saltarse el filtro, perder o duplicar
historias, llenar el disco o quedarse con la instancia al registrarse."""

import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from conftest import auth, register, story, wav
from voces.config import Settings, get_settings
from voces.main import app
from voces.moderation import hold_reason


def _put(client: TestClient, token: str, story_id, **changes):
    return client.put(f"/api/v1/stories/{story_id}", json=story(**changes), headers=auth(token))


def _audio(client: TestClient, token: str, story_id, content: bytes | None = None, name="voz.wav", kind="audio/wav"):
    return client.post(
        f"/api/v1/stories/{story_id}/audio",
        headers=auth(token),
        files={"file": (name, wav() if content is None else content, kind)},
    )


def _files(client: TestClient) -> list[Path]:
    root = Path(app.dependency_overrides.get(get_settings, get_settings)().media_root)
    return [path for path in root.rglob("*") if path.is_file()]


# --- El filtro ---


def test_no_se_salta_el_filtro_corrigiendo_y_subiendo_un_audio(auto_client: TestClient):
    register(auto_client, "ana@example.com")
    token = register(auto_client, "luis@example.com", "Luis")
    created = auto_client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    auto_client.patch(
        f"/api/v1/stories/{created['id']}", json={"body": "Compra en www.tienda.es"}, headers=auth(token)
    )
    after = _audio(auto_client, token, created["id"]).json()
    assert (after["status"], after["review_reason"]) == ("pending_review", "link")


def test_corregir_lo_que_fallaba_la_publica_sola(auto_client: TestClient):
    register(auto_client, "ana@example.com")
    token = register(auto_client, "luis@example.com", "Luis")
    held = auto_client.post(
        "/api/v1/stories", json=story(body="Más en www.tienda.es"), headers=auth(token)
    ).json()
    assert held["status"] == "pending_review"
    fixed = auto_client.patch(
        f"/api/v1/stories/{held['id']}", json={"body": "Allí se juntaban al anochecer."}, headers=auth(token)
    )
    assert fixed.status_code == 200, fixed.text
    assert (fixed.json()["status"], fixed.json()["review_reason"]) == ("published", None)


def test_poner_texto_a_una_que_esperaba_audio_la_publica(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    created = auto_client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    assert created["review_reason"] == "awaiting_media"
    fixed = auto_client.patch(
        f"/api/v1/stories/{created['id']}", json={"body": "Allí se juntaban al anochecer."}, headers=auth(token)
    ).json()
    assert fixed["status"] == "published"


@pytest.mark.parametrize("field", ["transcript", "narrator_relation", "place_name", "place_description"])
def test_el_filtro_mira_todo_lo_que_se_ve(auto_client: TestClient, field: str):
    token = register(auto_client, "ana@example.com")
    payload = story()
    bad = "www.tienda.es"
    if field.startswith("place_"):
        payload["place"] = {**payload["place"], field.removeprefix("place_"): bad}
    else:
        payload[field] = bad
    created = auto_client.post("/api/v1/stories", json=payload, headers=auth(token)).json()
    assert (created["status"], created["review_reason"]) == ("pending_review", "link")


def test_retirada_por_moderacion_no_vuelve_sola_al_corregirla(auto_client: TestClient):
    admin = register(auto_client, "ana@example.com")
    token = register(auto_client, "luis@example.com", "Luis")
    created = auto_client.post("/api/v1/stories", json=story(), headers=auth(token)).json()
    auto_client.post(f"/api/v1/stories/{created['id']}/unpublish", headers=auth(admin))
    fixed = auto_client.patch(
        f"/api/v1/stories/{created['id']}", json={"title": "Otro título"}, headers=auth(token)
    ).json()
    assert (fixed["status"], fixed["review_reason"]) == ("pending_review", "unpublished")


@pytest.mark.parametrize("piece", ["abcdefghij", "a-", "1 a", "a."])
def test_un_texto_enorme_no_bloquea_el_filtro(piece: str):
    started = time.perf_counter()
    hold_reason(piece * (100_000 // len(piece)), None, None)
    assert time.perf_counter() - started < 1.5


def test_un_texto_desmedido_no_se_guarda(client: TestClient):
    token = register(client, "ana@example.com")
    response = client.post("/api/v1/stories", json=story(body="hola " * 5000), headers=auth(token))
    assert response.status_code == 422


# --- Guardar dos veces ---


def test_guardar_otra_vez_no_duplica_y_cambia_todo(client: TestClient):
    token = register(client, "ana@example.com")
    story_id = uuid4()
    first = _put(client, token, story_id, body=None)
    assert first.status_code == 200, first.text
    assert first.json()["id"] == str(story_id)
    again = _put(client, token, story_id, title="Otro título", license="CC0-1.0", narrator_deceased=False)
    assert again.status_code == 200, again.text
    assert again.json()["title"] == "Otro título"
    assert again.json()["license"] == "CC0-1.0"
    assert again.json()["narrator_deceased"] is False
    assert again.json()["number"] == first.json()["number"]
    assert len(client.get("/api/v1/stories/mine", headers=auth(token)).json()) == 1


def test_reintentar_una_ya_publicada_la_devuelve_tal_cual(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    story_id = uuid4()
    assert _put(auto_client, token, story_id).json()["status"] == "published"
    again = _put(auto_client, token, story_id, title="Otro título")
    assert again.status_code == 200, again.text
    assert again.json()["title"] == story()["title"]


def test_nadie_reemplaza_la_historia_de_otra_cuenta(client: TestClient):
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    story_id = uuid4()
    _put(client, ana, story_id)
    assert _put(client, luis, story_id).status_code == 404


def test_dos_guardados_a_la_vez_dejan_una_historia(client: TestClient):
    token = register(client, "ana@example.com")
    story_id = uuid4()
    with ThreadPoolExecutor(4) as pool:
        codes = [r.status_code for r in pool.map(lambda _: _put(client, token, story_id), range(4))]
    assert codes == [200] * 4
    assert len(client.get("/api/v1/stories/mine", headers=auth(token)).json()) == 1


def test_una_cuenta_nueva_tiene_un_tope_al_dia(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    for number in range(5):
        response = auto_client.post("/api/v1/stories", json=story(title=f"Historia {number}"), headers=auth(token))
        assert response.status_code == 201, response.text
    extra = auto_client.post("/api/v1/stories", json=story(title="Una más"), headers=auth(token))
    assert extra.status_code == 429
    assert "Mañana" in extra.json()["detail"]


def test_el_tope_al_dia_aguanta_envios_a_la_vez(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    with ThreadPoolExecutor(8) as pool:
        codes = [r.status_code for r in pool.map(lambda _: _put(auto_client, token, uuid4()), range(8))]
    assert sorted(codes) == [200] * 5 + [429] * 3


def test_reemplazar_mueve_el_sitio_y_arregla_su_descripcion(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    story_id = uuid4()
    place = story()["place"]
    held = _put(auto_client, token, story_id, place={**place, "description": "Llama al 612345678"}).json()
    assert held["review_reason"] == "contact"
    moved = {**place, "latitude": place["latitude"] + 0.0001, "description": "Junto al quiosco"}
    fixed = _put(auto_client, token, story_id, place=moved).json()
    assert fixed["status"] == "published"
    assert fixed["place"]["latitude"] == pytest.approx(moved["latitude"], abs=1e-6)


# --- Los audios ---


def test_lo_que_no_es_audio_no_se_guarda(client: TestClient):
    token = register(client, "ana@example.com")
    created = client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    before = len(_files(client))
    response = _audio(client, token, created["id"], b"<html>no soy un audio</html>" * 50, "voz.mp3", "audio/mpeg")
    assert response.status_code == 422, response.text
    assert len(_files(client)) == before


def test_un_audio_nuevo_reemplaza_al_anterior(client: TestClient):
    token = register(client, "ana@example.com")
    created = client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    _audio(client, token, created["id"])
    before = len(_files(client))
    after = _audio(client, token, created["id"], wav(seconds=2)).json()
    assert [media["duration_seconds"] for media in after["media"]] == [2]
    assert len(_files(client)) == before


def test_el_espacio_por_cuenta_tiene_tope(client: TestClient):
    register(client, "ana@example.com")
    token = register(client, "luis@example.com", "Luis")
    first = client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    second = client.post("/api/v1/stories", json=story(body=None, title="Otra"), headers=auth(token)).json()
    size = len(wav())
    app.dependency_overrides[get_settings] = lambda: Settings(auto_publish=False, max_user_bytes=size + 10)
    try:
        assert _audio(client, token, first["id"]).status_code == 201
        assert _audio(client, token, second["id"]).status_code == 413
    finally:
        app.dependency_overrides.pop(get_settings, None)


def test_un_audio_demasiado_grande_se_corta(client: TestClient):
    token = register(client, "ana@example.com")
    created = client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    before = len(_files(client))
    app.dependency_overrides[get_settings] = lambda: Settings(auto_publish=False, max_audio_bytes=1000)
    try:
        assert _audio(client, token, created["id"]).status_code == 413
    finally:
        app.dependency_overrides.pop(get_settings, None)
    assert len(_files(client)) == before


def test_un_archivo_trucado_no_agota_la_memoria(client: TestClient):
    import resource

    token = register(client, "ana@example.com")
    created = client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    # Millones de trozos vacíos: leerlos todos pide más de 600 MB.
    empty = b"\x00\x00\x00\x08free" * 3_000_000
    trick = b"\x00\x00\x00\x10ftypM4A \x00\x00\x00\x00" + empty
    started = time.perf_counter()
    assert _audio(client, token, created["id"], trick, "voz.m4a", "audio/mp4").status_code == 422
    assert time.perf_counter() - started < 15
    assert resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss < 300 * 1024


def test_un_mp3_con_etiquetas_se_reconoce(tmp_path: Path):
    from voces.audio import probe

    # Tramas MPEG-1 capa III, 128 kbps y 44,1 kHz, tras una etiqueta ID3 vacía.
    song = tmp_path / "cancion"
    song.write_bytes(b"ID3\x04\x00\x00\x00\x00\x00\x64" + bytes(100) + (b"\xff\xfb\x90\x00" + bytes(413)) * 115)
    extension, seconds = probe(song)
    assert extension == ".mp3"
    assert 2 <= seconds <= 4


def test_lo_que_dejo_a_medias_un_corte_se_limpia(client: TestClient):
    import os

    token = register(client, "ana@example.com")
    created = client.post("/api/v1/stories", json=story(body=None), headers=auth(token)).json()
    root = Path(get_settings().media_root)
    root.mkdir(parents=True, exist_ok=True)
    old, recent = root / ".subida-vieja", root / ".subida-ahora"
    old.write_bytes(b"x")
    recent.write_bytes(b"x")
    os.utime(old, (time.time() - 7200,) * 2)
    try:
        assert _audio(client, token, created["id"]).status_code == 201
        assert not old.exists()
        assert recent.exists()
    finally:
        recent.unlink(missing_ok=True)


# --- Las cuentas ---


def test_equivocarse_al_registrarse_no_gasta_las_altas(client: TestClient):
    register(client, "ana@example.com")
    body = {"email": "ana@example.com", "password": "secreto-1", "display_name": "Ana"}
    codes = [client.post("/api/v1/auth/register", json=body).status_code for _ in range(12)]
    assert codes == [409] * 12
    register(client, "luis@example.com", "Luis")


def test_entrar_con_una_contrasena_larguisima_no_rompe(client: TestClient):
    register(client, "ana@example.com")
    body = {"email": "ana@example.com", "password": "ñ" * 100}
    assert client.post("/api/v1/auth/login", json=body).status_code == 401


def test_registrarse_primero_no_da_el_mando(client: TestClient):
    body = {"email": "quien@example.com", "password": "secreto-1", "display_name": "Quien sea"}
    token = client.post("/api/v1/auth/register", json=body).json()["access_token"]
    assert client.get("/api/v1/auth/me", headers=auth(token)).json()["role"] == "contributor"


def test_el_mando_se_da_por_comando(client: TestClient):
    from voces.admin import set_role
    from voces.db import get_session

    body = {"email": "quien@example.com", "password": "secreto-1", "display_name": "Quien sea"}
    token = client.post("/api/v1/auth/register", json=body).json()["access_token"]
    session = next(get_session())
    try:
        assert set_role(session, "Quien@example.com", "admin") is True
        assert set_role(session, "nadie@example.com", "admin") is False
    finally:
        session.close()
    assert client.get("/api/v1/auth/me", headers=auth(token)).json()["role"] == "admin"


def test_probar_contrasenas_sin_parar_se_corta(client: TestClient):
    register(client, "ana@example.com")
    body = {"email": "ana@example.com", "password": "no-es-esta"}
    codes = [client.post("/api/v1/auth/login", json=body).status_code for _ in range(11)]
    assert codes[:10] == [401] * 10
    assert codes[10] == 429


def test_una_contrasena_con_tildes_demasiado_larga_se_explica(client: TestClient):
    body = {"email": "ana@example.com", "password": "ñ" * 60, "display_name": "Ana"}
    assert client.post("/api/v1/auth/register", json=body).status_code == 422


def test_una_sesion_caducada_no_impide_leer_lo_publico(auto_client: TestClient):
    token = register(auto_client, "ana@example.com")
    created = auto_client.post("/api/v1/stories", json=story(), headers=auth(token)).json()
    response = auto_client.get(f"/api/v1/stories/{created['id']}", headers=auth("caducada"))
    assert response.status_code == 200


def test_un_tipo_de_lugar_raro_no_rompe_el_servidor(client: TestClient):
    token = register(client, "ana@example.com")
    payload = story()
    payload["place"] = {**payload["place"], "place_type": "castillo"}
    assert client.post("/api/v1/stories", json=payload, headers=auth(token)).status_code == 422


def test_una_publicada_se_retira_se_corrige_y_vuelve_al_mapa(auto_client: TestClient):
    """Lo que hace la app si se cambia algo tras un envío a medias."""
    token = register(auto_client, "ana@example.com")
    story_id = uuid4()
    first = _put(auto_client, token, story_id).json()
    assert first["status"] == "published"
    url = f"/api/v1/stories/{story_id}"
    assert auto_client.post(f"{url}/withdraw", headers=auth(token)).status_code == 200
    place = {**story()["place"], "latitude": 41.0, "longitude": -3.0, "approximate": True}
    fixed = _put(auto_client, token, story_id, place=place)
    assert fixed.status_code == 200, fixed.text
    if fixed.json()["review_reason"] == "withdrawn":
        auto_client.post(f"{url}/restore", headers=auth(token))
    seen = auto_client.get(url).json()
    assert seen["status"] == "published"
    assert seen["place"]["approximate"] is True
    assert seen["place"]["latitude"] != first["place"]["latitude"]


def test_una_leyenda_puede_ser_de_hace_siglos(client: TestClient):
    token = register(client, "ana@example.com")
    assert _put(client, token, uuid4(), decade_approx=1492).json()["decade_approx"] == 1492
