"""La cosa con la que se ve cada historia en el mapa."""

import pytest
from fastapi.testclient import TestClient

from conftest import auth, register, story
from voces.schemas import CATEGORIES, SYMBOL_BY_CATEGORY, SYMBOLS


def _create(client: TestClient, token: str, **changes):
    return client.post("/api/v1/stories", json=story(**changes), headers=auth(token))


def test_se_guarda_y_sale_en_el_mapa(client: TestClient):
    admin = register(client, "admin@example.com")
    created = _create(client, admin, symbol="tren")
    assert created.status_code == 201, created.text
    assert created.json()["symbol"] == "tren"
    client.post(f"/api/v1/stories/{created.json()['id']}/publish", headers=auth(admin))
    seen = client.get("/api/v1/stories/map", params={"west": -180, "south": -89, "east": 180, "north": 89})
    assert [item["symbol"] for item in seen.json()] == ["tren"]


def test_reemplazarla_cambia_la_cosa(client: TestClient):
    token = register(client, "ana@example.com")
    story_id = _create(client, token, symbol="tren").json()["id"]
    response = client.put(f"/api/v1/stories/{story_id}", json=story(symbol="barco"), headers=auth(token))
    assert response.json()["symbol"] == "barco"


@pytest.mark.parametrize("category", CATEGORIES)
def test_sin_ella_toca_por_tipo(client: TestClient, category: str):
    token = register(client, "ana@example.com")
    created = _create(client, token, category=category)
    assert created.json()["symbol"] == SYMBOL_BY_CATEGORY[category]
    assert SYMBOL_BY_CATEGORY[category] in SYMBOLS


def test_una_desconocida_se_rechaza(client: TestClient):
    token = register(client, "ana@example.com")
    assert _create(client, token, symbol="dragon").status_code == 422


def test_un_tipo_desconocido_se_sigue_rechazando(client: TestClient):
    token = register(client, "ana@example.com")
    assert _create(client, token, category="nada").status_code == 422


def test_reemplazarla_sin_cosa_conserva_la_elegida(client: TestClient):
    token = register(client, "ana@example.com")
    story_id = _create(client, token, symbol="tren").json()["id"]
    response = client.put(f"/api/v1/stories/{story_id}", json=story(title="Otro título"), headers=auth(token))
    assert (response.json()["title"], response.json()["symbol"]) == ("Otro título", "tren")
