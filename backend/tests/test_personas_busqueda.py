"""Las personas que contaron las historias y la búsqueda por palabras."""

import os

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from conftest import auth, register, story


def _create(client: TestClient, token: str, title: str = "La esquina", **changes) -> dict:
    response = client.post("/api/v1/stories", json=story(title, **changes), headers=auth(token))
    assert response.status_code == 201, response.text
    return response.json()


def _publish(client: TestClient, admin: str, story_id: str) -> None:
    response = client.post(f"/api/v1/stories/{story_id}/publish", headers=auth(admin))
    assert response.status_code == 200, response.text


def _published(client: TestClient, admin: str, token: str, title: str = "La esquina", **changes) -> dict:
    created = _create(client, token, title, **changes)
    _publish(client, admin, created["id"])
    return created


def _person(client: TestClient, person_id: str, token: str | None = None):
    return client.get(f"/api/v1/people/{person_id}", headers=auth(token) if token else {})


def _titles(response) -> list[str]:
    assert response.status_code == 200, response.text
    return sorted(item["title"] for item in response.json()["stories"])


def _people_rows() -> list[str]:
    engine = create_engine(os.environ["DATABASE_URL"])
    with engine.connect() as conn:
        rows = [str(value) for value in conn.execute(text("SELECT id FROM people")).scalars()]
    engine.dispose()
    return rows


def _search(client: TestClient, q: str) -> list[str]:
    response = client.get("/api/v1/stories/search", params={"q": q})
    assert response.status_code == 200, response.text
    return sorted(item["title"] for item in response.json())


# --- Personas ---


def test_el_mismo_narrador_de_una_cuenta_es_una_persona(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    first = _published(client, admin, ana, "Uno", narrator_name="José Pérez")
    second = _published(client, admin, ana, "Dos", narrator_name="  josé pérez ", narrator_relation="Abuelo")

    assert first["person_id"] is not None
    assert second["person_id"] == first["person_id"]
    page = _person(client, first["person_id"])
    assert _titles(page) == ["Dos", "Uno"]
    assert page.json()["id"] == first["person_id"]
    assert page.json()["deceased"] is True
    assert len(_people_rows()) == 1


def test_otra_cuenta_u_otro_parentesco_es_otra_persona(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    mine = _create(client, ana, "Uno")
    theirs = _create(client, luis, "Dos")
    other_relation = _create(client, ana, "Tres", narrator_relation="vecino")

    assert len({mine["person_id"], theirs["person_id"], other_relation["person_id"]}) == 3


def test_sin_nombre_no_hay_persona(client: TestClient):
    token = register(client, "ana@example.com")
    assert _create(client, token, narrator_name=None)["person_id"] is None
    assert _create(client, token, narrator_name="   ")["person_id"] is None
    assert _people_rows() == []


def test_la_pagina_esconde_lo_que_no_esta_publicado(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    _published(client, admin, ana, "Visible")
    withdrawn = _published(client, admin, ana, "Retirada")
    assert client.post(f"/api/v1/stories/{withdrawn['id']}/withdraw", headers=auth(ana)).status_code == 200
    pending = _create(client, ana, "Pendiente")
    person_id = pending["person_id"]

    assert _titles(_person(client, person_id)) == ["Visible"]
    assert _titles(_person(client, person_id, luis)) == ["Visible"]
    assert _titles(_person(client, person_id, ana)) == ["Pendiente", "Retirada", "Visible"]


def test_sin_nada_visible_la_persona_no_esta(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    person_id = _create(client, ana)["person_id"]

    assert _person(client, person_id).status_code == 404
    assert _person(client, person_id, luis).status_code == 404
    assert _person(client, person_id, ana).status_code == 200


@pytest.mark.parametrize("method", ["put", "patch"])
def test_cambiar_el_nombre_reenlaza_y_borra_la_persona_huerfana(client: TestClient, method: str):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    created = _create(client, ana)
    changes = story(narrator_name="Carmen") if method == "put" else {"narrator_name": "Carmen"}

    response = client.request(method.upper(), f"/api/v1/stories/{created['id']}", json=changes, headers=auth(ana))

    assert response.status_code == 200, response.text
    new_id = response.json()["person_id"]
    assert new_id not in (None, created["person_id"])
    assert _people_rows() == [new_id]
    assert _person(client, created["person_id"], ana).status_code == 404
    assert _person(client, new_id, ana).json()["name"] == "Carmen"


def test_borrar_la_ultima_historia_borra_la_persona(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    first = _create(client, ana, "Uno")
    second = _create(client, ana, "Dos")

    assert client.delete(f"/api/v1/stories/{first['id']}", headers=auth(ana)).status_code == 204
    assert _people_rows() == [first["person_id"]]
    assert client.delete(f"/api/v1/stories/{second['id']}", headers=auth(ana)).status_code == 204
    assert _people_rows() == []


def test_las_personas_conocidas_son_solo_las_propias(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    luis = register(client, "luis@example.com", "Luis")
    mine = _create(client, ana, "Uno")
    _create(client, ana, "Dos")
    _create(client, luis, "Tres", narrator_name="Carmen")

    known = client.get("/api/v1/people/known", headers=auth(ana))

    assert known.status_code == 200, known.text
    assert [(p["id"], p["name"], p["stories"]) for p in known.json()] == [(mine["person_id"], "José", 2)]
    assert client.get("/api/v1/people/known").status_code == 401


def test_al_borrar_la_cuenta_solo_queda_la_persona_que_no_era_ella(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    told = _published(client, admin, ana, "Del abuelo", consent_by="narrator")
    own = _published(
        client,
        admin,
        ana,
        "Mía",
        narrator_name="Ana",
        narrator_relation=None,
        narrator_deceased=False,
        consent_by="self",
    )

    response = client.post(
        "/api/v1/auth/me/delete",
        json={"password": "una-clave-larga", "keep_stories": True},
        headers=auth(ana),
    )

    assert response.status_code == 204, response.text
    assert _titles(_person(client, told["person_id"])) == ["Del abuelo"]
    assert client.get(f"/api/v1/stories/{own['id']}").json()["person_id"] is None
    assert _person(client, own["person_id"]).status_code == 404
    assert _people_rows() == [told["person_id"]]


# --- Búsqueda ---


@pytest.mark.parametrize(
    "q",
    [
        "campanario",  # título
        "panadero",  # relato
        "Remedios",  # quién lo contó
        "Valdehierro",  # nombre del lugar
        "panadero Valdehierro",  # repartidas entre texto y lugar
        "cancion",  # sin tilde
        "CANCIÓN",
        "ultramar",  # última palabra sin terminar
        "campana",  # plural
    ],
)
def test_la_busqueda_encuentra(client: TestClient, q: str):
    admin = register(client, "admin@example.com")
    place = {**story()["place"], "name": "Fuente de Valdehierro"}
    _published(
        client,
        admin,
        admin,
        "El campanario",
        body="El panadero cantaba una canción junto a los ultramarinos cuando sonaban las campanas.",
        narrator_name="Remedios",
        place=place,
    )
    _published(client, admin, admin, "Otra cosa", body="Nada que ver.")

    assert _search(client, q) == ["El campanario"]


def test_la_busqueda_no_enseña_lo_que_no_esta_publicado(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    _published(client, admin, ana, "Molino visible")
    withdrawn = _published(client, admin, ana, "Molino retirado")
    assert client.post(f"/api/v1/stories/{withdrawn['id']}/withdraw", headers=auth(ana)).status_code == 200
    _create(client, ana, "Molino pendiente")

    assert _search(client, "molino") == ["Molino visible"]
    mine = client.get("/api/v1/stories/search", params={"q": "molino"}, headers=auth(ana))
    assert [item["title"] for item in mine.json()] == ["Molino visible"]


@pytest.mark.parametrize("q", ["la", "de la", "&|!:*'", "()", "\\\\ <->"])
def test_una_busqueda_sin_palabras_utiles_no_da_nada(client: TestClient, q: str):
    admin = register(client, "admin@example.com")
    _published(client, admin, admin, "La esquina de la plaza")

    assert _search(client, q) == []


def test_una_sola_letra_no_se_busca(client: TestClient):
    assert client.get("/api/v1/stories/search", params={"q": "a"}).status_code == 422
