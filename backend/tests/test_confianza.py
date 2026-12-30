"""Confianza: zona aproximada, consentimiento, retirar, borrar y denunciar."""

import os
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from conftest import auth, register, story, wav
from test_avisos import FakeSender, _device, sender  # noqa: F401
from voces.config import get_settings
from voces.main import app

EXACT = (40.41678, -3.70379)
ROUNDED = (40.42, -3.70)


def _rows(query: str, **params) -> list[dict]:
    engine = create_engine(os.environ["DATABASE_URL"])
    with engine.connect() as conn:
        found = [dict(row) for row in conn.execute(text(query), params).mappings()]
    engine.dispose()
    return found


def _place(latitude: float, longitude: float, approximate: bool = False) -> dict:
    return story()["place"] | {"latitude": latitude, "longitude": longitude, "approximate": approximate}


def _create(client: TestClient, token: str, title: str = "La esquina", **changes) -> dict:
    response = client.post("/api/v1/stories", json=story(title, **changes), headers=auth(token))
    assert response.status_code == 201, response.text
    return response.json()


def _published(client: TestClient, admin: str, token: str, title: str = "La esquina", **changes) -> dict:
    created = _create(client, token, title, **changes)
    response = client.post(f"/api/v1/stories/{created['id']}/publish", headers=auth(admin))
    assert response.status_code == 200, response.text
    return response.json()


def _audio(client: TestClient, token: str, story_id: str) -> Path:
    response = client.post(
        f"/api/v1/stories/{story_id}/audio",
        headers=auth(token),
        files={"file": ("voz.wav", wav(), "audio/wav")},
    )
    assert response.status_code == 201, response.text
    key = _rows("SELECT storage_key FROM media_assets WHERE story_id = :id", id=story_id)[0]["storage_key"]
    path = Path(get_settings().media_root) / key
    assert path.is_file()
    return path


def _on_map(client: TestClient) -> list[str]:
    response = client.get("/api/v1/stories/map", params={"west": -4, "south": 40, "east": -3, "north": 41})
    assert response.status_code == 200, response.text
    return [item["id"] for item in response.json()]


def _in_review(client: TestClient, admin: str) -> list[str]:
    return [item["id"] for item in client.get("/api/v1/stories/review", headers=auth(admin)).json()]


def _from(ip: str) -> TestClient:
    return TestClient(app, client=(ip, 50000))


def _report(ip: str, story_id: str, token: str | None = None, reason: str = "false"):
    return _from(ip).post(
        f"/api/v1/stories/{story_id}/report",
        json={"reason": reason},
        headers=auth(token) if token else {},
    )


# --- Zona aproximada ---


def test_la_zona_aproximada_no_enseña_ni_guarda_el_punto_exacto(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token, place=_place(*EXACT, approximate=True))
    assert created["place"]["approximate"] is True
    assert (created["place"]["latitude"], created["place"]["longitude"]) == ROUNDED
    read = client.get(f"/api/v1/stories/{created['id']}", headers=auth(token)).json()
    assert (read["place"]["latitude"], read["place"]["longitude"]) == ROUNDED
    stored = _rows(
        "SELECT ST_Y(location::geometry) AS lat, ST_X(location::geometry) AS lng, approximate FROM places"
    )
    assert [(row["lat"], row["lng"], row["approximate"]) for row in stored] == [(*ROUNDED, True)]


def test_dos_guardados_con_el_mismo_punto_aproximado_dejan_un_lugar(client: TestClient):
    token = register(client, "ana@example.com")
    first = _create(client, token, place=_place(*EXACT, approximate=True))
    second = _create(client, token, "Otra", place=_place(*EXACT, approximate=True))
    assert first["place"]["id"] == second["place"]["id"]
    assert len(_rows("SELECT id FROM places")) == 1


def test_un_lugar_exacto_y_uno_aproximado_no_se_juntan(client: TestClient):
    token = register(client, "ana@example.com")
    exact = _create(client, token, place=_place(*ROUNDED))
    vague = _create(client, token, "Otra", place=_place(*ROUNDED, approximate=True))
    assert exact["place"]["id"] != vague["place"]["id"]
    assert (exact["place"]["approximate"], vague["place"]["approximate"]) == (False, True)


# --- Consentimiento ---


def test_quien_dio_el_permiso_se_guarda_y_se_devuelve(client: TestClient):
    token = register(client, "ana@example.com")
    created = _create(client, token, consent_by="family")
    assert created["consent_by"] == "family"
    read = client.get(f"/api/v1/stories/{created['id']}", headers=auth(token)).json()
    assert read["consent_by"] == "family"
    assert _create(client, token, "Otra")["consent_by"] is None


# --- Retirar ---


def test_el_autor_retira_y_recupera_su_historia(auto_client: TestClient):
    admin = register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    created = _create(auto_client, ana)
    url = f"/api/v1/stories/{created['id']}"
    assert created["id"] in _on_map(auto_client)

    withdrawn = auto_client.post(f"{url}/withdraw", headers=auth(ana))
    assert withdrawn.status_code == 200, withdrawn.text
    assert (withdrawn.json()["status"], withdrawn.json()["review_reason"]) == ("pending_review", "withdrawn")
    assert withdrawn.json()["published_at"] is None
    assert created["id"] not in _on_map(auto_client)
    assert created["id"] not in _in_review(auto_client, admin)

    restored = auto_client.post(f"{url}/restore", headers=auth(ana))
    assert restored.status_code == 200, restored.text
    assert restored.json()["status"] == "published"
    assert created["id"] in _on_map(auto_client)


def test_nadie_retira_ni_recupera_la_historia_de_otro(auto_client: TestClient):
    admin = register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    luis = register(auto_client, "luis@example.com")
    created = _create(auto_client, ana)
    url = f"/api/v1/stories/{created['id']}"
    for token in (luis, admin):
        assert auto_client.post(f"{url}/withdraw", headers=auth(token)).status_code == 404
    assert auto_client.post(f"{url}/withdraw", headers=auth(ana)).status_code == 200
    for token in (luis, admin):
        assert auto_client.post(f"{url}/restore", headers=auth(token)).status_code == 404


def test_corregir_una_retirada_no_la_vuelve_a_publicar(auto_client: TestClient):
    ana = register(auto_client, "ana@example.com")
    created = _create(auto_client, ana)
    url = f"/api/v1/stories/{created['id']}"
    auto_client.post(f"{url}/withdraw", headers=auth(ana))
    fixed = auto_client.patch(url, json={"title": "Otro título"}, headers=auth(ana))
    assert fixed.status_code == 200, fixed.text
    assert (fixed.json()["status"], fixed.json()["review_reason"]) == ("pending_review", "withdrawn")
    assert created["id"] not in _on_map(auto_client)


def test_moderacion_no_publica_una_retirada(auto_client: TestClient):
    admin = register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    created = _create(auto_client, ana)
    url = f"/api/v1/stories/{created['id']}"
    auto_client.post(f"{url}/withdraw", headers=auth(ana))
    assert auto_client.post(f"{url}/publish", headers=auth(admin)).status_code == 409
    assert auto_client.post(f"{url}/reject", headers=auth(admin)).status_code == 409
    assert created["id"] not in _on_map(auto_client)


# --- Borrar ---


def test_borrar_una_historia_se_lleva_el_lugar_vacio_y_el_audio(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    created = _published(client, admin, ana)
    path = _audio(client, ana, created["id"])
    response = client.delete(f"/api/v1/stories/{created['id']}", headers=auth(ana))
    assert response.status_code == 204, response.text
    assert _rows("SELECT id FROM stories") == []
    assert _rows("SELECT id FROM places") == []
    assert _rows("SELECT id FROM media_assets") == []
    assert not path.exists()


def test_borrar_no_quita_un_lugar_que_sigue_en_uso(client: TestClient):
    token = register(client, "ana@example.com")
    first = _create(client, token)
    second = _create(client, token, "Otra")
    assert first["place"]["id"] == second["place"]["id"]
    assert client.delete(f"/api/v1/stories/{first['id']}", headers=auth(token)).status_code == 204
    assert [str(row["id"]) for row in _rows("SELECT id FROM places")] == [second["place"]["id"]]
    assert [str(row["id"]) for row in _rows("SELECT id FROM stories")] == [second["id"]]


def test_solo_el_autor_o_el_admin_borran(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com")
    created = _published(client, admin, ana)
    url = f"/api/v1/stories/{created['id']}"
    assert client.delete(url, headers=auth(luis)).status_code == 404
    assert len(_rows("SELECT id FROM stories")) == 1
    assert client.delete(url, headers=auth(admin)).status_code == 204
    assert _rows("SELECT id FROM stories") == []


# --- Denuncias ---


def test_tres_denuncias_desde_tres_sitios_la_ocultan(auto_client: TestClient):
    admin = register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    for ip in ("203.0.113.1", "203.0.113.2"):
        assert _report(ip, created["id"]).status_code == 204
    assert created["id"] in _on_map(auto_client)
    assert _report("203.0.113.3", created["id"]).status_code == 204
    assert created["id"] not in _on_map(auto_client)
    hidden = auto_client.get(f"/api/v1/stories/{created['id']}", headers=auth(admin)).json()
    assert (hidden["status"], hidden["review_reason"]) == ("pending_review", "reported")
    assert hidden["published_at"] is None


def test_tres_denuncias_desde_la_misma_ip_no_la_ocultan(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    luis = register(auto_client, "luis@example.com")
    eva = register(auto_client, "eva@example.com")
    for token in (None, luis, eva):
        assert _report("203.0.113.1", created["id"], token).status_code == 204
    assert len(_rows("SELECT id FROM story_reports")) == 3
    assert created["id"] in _on_map(auto_client)


def test_repetir_la_denuncia_no_cuenta(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    for ip in ("203.0.113.1", "203.0.113.1", "203.0.113.1", "203.0.113.2"):
        assert _report(ip, created["id"]).status_code == 204
    assert len(_rows("SELECT id FROM story_reports")) == 2
    assert created["id"] in _on_map(auto_client)


def test_una_familia_con_cuenta_la_oculta_al_momento_una_sola_vez(auto_client: TestClient):
    admin = register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    luis = register(auto_client, "luis@example.com")
    eva = register(auto_client, "eva@example.com")
    assert _report("203.0.113.1", created["id"], luis, "family").status_code == 204
    assert created["id"] not in _on_map(auto_client)
    published = auto_client.post(f"/api/v1/stories/{created['id']}/publish", headers=auth(admin))
    assert published.status_code == 200, published.text
    assert _report("203.0.113.2", created["id"], eva, "family").status_code == 204
    assert created["id"] in _on_map(auto_client)


def test_una_familia_sin_cuenta_no_la_oculta(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    assert _report("203.0.113.1", created["id"], reason="family").status_code == 204
    assert created["id"] in _on_map(auto_client)


def test_la_ip_no_se_guarda_en_claro(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    luis = register(auto_client, "luis@example.com")
    _report("203.0.113.77", created["id"])
    _report("203.0.113.78", created["id"], luis)
    stored = _rows("SELECT * FROM story_reports")
    assert len(stored) == 2
    assert "203.0.113." not in str(stored)


def test_el_autor_no_denuncia_la_suya(auto_client: TestClient):
    ana = register(auto_client, "ana@example.com")
    created = _create(auto_client, ana)
    assert _report("203.0.113.1", created["id"], ana).status_code == 409
    assert _rows("SELECT id FROM story_reports") == []


def test_no_se_denuncia_lo_que_no_esta_publicado(client: TestClient):
    created = _create(client, register(client, "ana@example.com"))
    assert _report("203.0.113.1", created["id"]).status_code == 404


@pytest.mark.parametrize("hidden", [False, True])
def test_una_historia_borrada_no_se_vuelve_a_crear(auto_client: TestClient, hidden):
    register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    created = _create(auto_client, ana)
    url = f"/api/v1/stories/{created['id']}"
    if hidden:
        for ip in ("203.0.113.1", "203.0.113.2", "203.0.113.3"):
            assert _report(ip, created["id"]).status_code == 204
        assert created["id"] not in _on_map(auto_client)
    assert auto_client.delete(url, headers=auth(ana)).status_code == 204
    assert auto_client.put(url, json=story(), headers=auth(ana)).status_code == 410
    assert _rows("SELECT id FROM stories") == []


def test_repetir_como_familia_convierte_la_denuncia_y_la_oculta(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    luis = register(auto_client, "luis@example.com")
    assert _report("203.0.113.1", created["id"], luis).status_code == 204
    assert created["id"] in _on_map(auto_client)
    assert _report("203.0.113.1", created["id"], luis, "family").status_code == 204
    assert created["id"] not in _on_map(auto_client)
    assert [row["reason"] for row in _rows("SELECT reason FROM story_reports")] == ["family"]


def test_denunciar_con_una_sesion_que_no_vale_no_guarda_nada(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    assert _report("203.0.113.1", created["id"], "no-vale").status_code == 401
    assert _rows("SELECT id FROM story_reports") == []


def test_recuperar_no_avisa_a_quien_vigila_el_sitio(auto_client: TestClient, sender: FakeSender):
    register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    luis = register(auto_client, "luis@example.com")
    device = _device(auto_client, luis, "luis")
    watched = auto_client.post(
        "/api/v1/push/places",
        json={"name": "Mi pueblo", "latitude": 40.41, "longitude": -3.70, "radius_m": 2000},
        headers=auth(luis),
    )
    assert watched.status_code == 201, watched.text
    url = f"/api/v1/stories/{_create(auto_client, ana)['id']}"
    assert [m["kind"] for m in sender.to(device)] == ["nearby"]
    sender.sent.clear()
    assert auto_client.post(f"{url}/withdraw", headers=auth(ana)).status_code == 200
    restored = auto_client.post(f"{url}/restore", headers=auth(ana))
    assert restored.json()["status"] == "published", restored.text
    assert sender.to(device) == []


def test_repetir_la_peticion_de_familia_sin_cuenta_avisa_una_vez(auto_client: TestClient, sender: FakeSender):
    admin = register(auto_client, "admin@example.com")
    device = _device(auto_client, admin, "admin")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    for _ in range(2):
        assert _report("203.0.113.1", created["id"], reason="family").status_code == 204
    assert [m["title"] for m in sender.to(device)] == ["Una familia pide retirar una historia"]


@pytest.mark.parametrize(
    ("addresses", "reports", "visible"),
    [
        (("2001:db8:0:1::1", "2001:db8:0:1::2", "2001:db8:0:1:ffff::3"), 1, True),
        (("2001:db8:0:1::1", "2001:db8:0:2::1", "2001:db8:0:3::1"), 3, False),
        (("10.0.0.1", "::ffff:10.0.0.1"), 1, True),
    ],
)
def test_que_direcciones_cuentan_como_la_misma(auto_client: TestClient, addresses, reports, visible):
    register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    for ip in addresses:
        assert _report(ip, created["id"]).status_code == 204
    assert len(_rows("SELECT id FROM story_reports")) == reports
    assert (created["id"] in _on_map(auto_client)) is visible


def test_la_cola_trae_las_denuncias_y_publicar_borra_el_detalle(auto_client: TestClient):
    admin = register(auto_client, "admin@example.com")
    created = _create(auto_client, register(auto_client, "ana@example.com"))
    for number in (1, 2, 3):
        response = _from(f"203.0.113.{number}").post(
            f"/api/v1/stories/{created['id']}/report",
            json={"reason": "false", "detail": f"detalle {number}"},
        )
        assert response.status_code == 204, response.text
    queue = auto_client.get("/api/v1/stories/review", headers=auth(admin)).json()
    assert [item["id"] for item in queue] == [created["id"]]
    assert queue[0]["reports"] == [{"reason": "false", "detail": f"detalle {n}"} for n in (1, 2, 3)]
    published = auto_client.post(f"/api/v1/stories/{created['id']}/publish", headers=auth(admin))
    assert published.status_code == 200, published.text
    assert [row["detail"] for row in _rows("SELECT detail FROM story_reports")] == [None] * 3


def test_pasar_a_aproximada_no_deja_el_lugar_exacto_de_una_cuenta_borrada(client: TestClient):
    admin = register(client, "admin@example.com")
    eva = register(client, "eva@example.com")
    ana = register(client, "ana@example.com")
    first = _published(client, admin, eva, place=_place(*EXACT))
    second = _create(client, ana, "Otra", place=_place(*EXACT))
    assert second["place"]["id"] == first["place"]["id"]
    deleted = client.post("/api/v1/auth/me/delete", json={"password": "una-clave-larga"}, headers=auth(eva))
    assert deleted.status_code == 204, deleted.text
    changed = client.put(
        f"/api/v1/stories/{second['id']}",
        json=story("Otra", place=_place(*EXACT, approximate=True)),
        headers=auth(ana),
    )
    assert changed.status_code == 200, changed.text
    places = _rows("SELECT approximate, ST_Y(location::geometry) AS lat FROM places")
    assert places == [{"approximate": True, "lat": ROUNDED[0]}]


def test_guardar_y_borrar_la_cuenta_a_la_vez_no_da_500(client: TestClient):
    register(client, "admin@example.com")
    for turn in range(5):
        token = register(client, f"ana{turn}@example.com")
        barrier = threading.Barrier(2)

        def call(method: str, url: str, body: dict) -> int:
            other = TestClient(app, raise_server_exceptions=False)
            barrier.wait()
            return other.request(method, url, json=body, headers=auth(token)).status_code

        place = _place(*EXACT) | {"name": f"Sitio {turn}"}
        with ThreadPoolExecutor(max_workers=2) as pool:
            saved = pool.submit(call, "PUT", f"/api/v1/stories/{uuid4()}", story(place=place))
            deleted = pool.submit(call, "POST", "/api/v1/auth/me/delete", {"password": "una-clave-larga"})
            assert saved.result() in (200, 401)
            assert deleted.result() == 204
