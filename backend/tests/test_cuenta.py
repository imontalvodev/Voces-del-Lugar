"""La cuenta: recuperar la contraseña por correo y borrarla."""

import os
import re
import socketserver
import threading
from email import message_from_bytes, policy
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, text

from conftest import auth, register, story, wav
from voces.config import Settings, get_settings
from voces.mail import Mailer, get_mailer
from voces.main import app

PASSWORD = "una-clave-larga"
NEW_PASSWORD = "otra-clave-distinta"
CODE = re.compile(r"\b[A-Z2-9]{4}-[A-Z2-9]{4}\b")


class FakeMailer:
    ready = True

    def __init__(self):
        self.sent: list[tuple[str, str, str]] = []

    def send(self, to: str, subject: str, body: str) -> None:
        self.sent.append((to, subject, body))


@pytest.fixture
def mailer():
    fake = FakeMailer()
    app.dependency_overrides[get_mailer] = lambda: fake
    yield fake
    app.dependency_overrides.pop(get_mailer, None)


def _sql(query: str, **params) -> list[dict]:
    engine = create_engine(os.environ["DATABASE_URL"])
    with engine.begin() as conn:
        result = conn.execute(text(query), params)
        found = [dict(row) for row in result.mappings()] if result.returns_rows else []
    engine.dispose()
    return found


def _forgot(client: TestClient, email: str):
    return client.post("/api/v1/auth/forgot", json={"email": email})


def _ask_code(client: TestClient, mailer: FakeMailer, email: str = "ana@example.com") -> str:
    assert _forgot(client, email).status_code == 202
    to, _, body = mailer.sent[-1]
    assert to == email
    return CODE.search(body).group()


def _reset(client: TestClient, code: str, password: str = NEW_PASSWORD, email: str = "ana@example.com"):
    return client.post("/api/v1/auth/reset", json={"email": email, "code": code, "password": password})


def _login(client: TestClient, password: str):
    return client.post("/api/v1/auth/login", json={"email": "ana@example.com", "password": password})


def _me(client: TestClient, token: str) -> int:
    return client.get("/api/v1/auth/me", headers=auth(token)).status_code


def _delete_account(client: TestClient, token: str, password: str = PASSWORD, **changes):
    return client.post("/api/v1/auth/me/delete", json={"password": password, **changes}, headers=auth(token))


def _create(client: TestClient, token: str, title: str = "La esquina") -> str:
    response = client.post("/api/v1/stories", json=story(title), headers=auth(token))
    assert response.status_code == 201, response.text
    return response.json()["id"]


def _audio(client: TestClient, token: str, story_id: str) -> Path:
    response = client.post(
        f"/api/v1/stories/{story_id}/audio",
        headers=auth(token),
        files={"file": ("voz.wav", wav(), "audio/wav")},
    )
    assert response.status_code == 201, response.text
    key = _sql("SELECT storage_key FROM media_assets WHERE story_id = :id", id=story_id)[0]["storage_key"]
    path = Path(get_settings().media_root) / key
    assert path.is_file()
    return path


# --- Recuperar la contraseña ---


def test_pedir_codigo_de_un_correo_desconocido_responde_igual(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    unknown = _forgot(client, "nadie@example.com")
    assert mailer.sent == []
    known = _forgot(client, "ana@example.com")
    assert (unknown.status_code, unknown.json()) == (known.status_code, known.json()) == (202, {})
    assert len(mailer.sent) == 1


@pytest.mark.parametrize("typed", [str, lambda code: code.replace("-", "").lower()])
def test_con_el_codigo_del_correo_se_cambia_la_contrasena(client: TestClient, mailer: FakeMailer, typed):
    old = register(client, "ana@example.com")
    response = _reset(client, typed(_ask_code(client, mailer)))
    assert response.status_code == 200, response.text
    assert _me(client, old) == 401
    assert _me(client, response.json()["access_token"]) == 200
    assert _login(client, PASSWORD).status_code == 401
    assert _login(client, NEW_PASSWORD).status_code == 200


def test_el_codigo_vale_una_vez(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    code = _ask_code(client, mailer)
    assert _reset(client, code).status_code == 200
    assert _reset(client, code, "una-tercera-clave").status_code == 400


def test_un_codigo_caducado_no_vale(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    code = _ask_code(client, mailer)
    _sql("UPDATE password_resets SET expires_at = now() - interval '1 minute'")
    assert _reset(client, code).status_code == 400
    assert _login(client, PASSWORD).status_code == 200


def _from(ip: str) -> TestClient:
    return TestClient(app, client=(ip, 50000))


def test_veinte_fallos_no_queman_el_codigo(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    code = _ask_code(client, mailer)
    wrong = "AAAA-AAAA" if code != "AAAA-AAAA" else "BBBB-BBBB"
    tries = [_reset(_from(f"203.0.113.{n % 4 + 1}"), wrong).status_code for n in range(20)]
    assert tries == [400] * 20
    assert _reset(client, code).status_code == 200


def test_con_mil_fallos_el_codigo_muere_y_se_manda_otro(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    code = _ask_code(client, mailer)
    _sql("UPDATE password_resets SET attempts = 1000")
    assert _reset(client, code).status_code == 400
    fresh = _ask_code(client, mailer)
    assert fresh != code
    assert _reset(client, fresh).status_code == 200


def test_pedirlo_otra_vez_manda_el_mismo_codigo(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    first = _ask_code(client, mailer)
    second = _ask_code(client, mailer)
    assert first == second
    assert len(mailer.sent) == 2
    assert _reset(client, first).status_code == 200


def test_pasado_el_tope_por_cuenta_no_se_manda_y_el_codigo_sigue(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    for n in range(10):
        code = _ask_code(_from(f"203.0.113.{n + 1}"), mailer)
    over = _forgot(_from("203.0.113.50"), "ana@example.com")
    assert (over.status_code, over.json()) == (202, {})
    assert len(mailer.sent) == 10
    assert _reset(client, code).status_code == 200


def test_sin_correo_configurado_se_dice(client: TestClient, mailer: FakeMailer):
    register(client, "ana@example.com")
    mailer.ready = False
    assert _forgot(client, "ana@example.com").status_code == 503
    assert mailer.sent == []


# --- Borrar la cuenta ---


def test_borrar_la_cuenta_se_lleva_todo(client: TestClient):
    register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    story_id = _create(client, ana)
    path = _audio(client, ana, story_id)
    assert _delete_account(client, ana, "no-es-esta").status_code == 403
    assert _me(client, ana) == 200
    response = _delete_account(client, ana)
    assert response.status_code == 204, response.text
    assert _me(client, ana) == 401
    assert _sql("SELECT id FROM users WHERE email = 'ana@example.com'") == []
    assert _sql("SELECT id FROM stories") == []
    assert _sql("SELECT id FROM places") == []
    assert _sql("SELECT id FROM media_assets") == []
    assert not path.exists()


def test_dejar_las_publicadas_las_firma_cuenta_borrada(client: TestClient):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    kept = _create(client, ana, "La fuente")
    pending = _create(client, ana, "El cántaro")
    kept_path = _audio(client, ana, kept)
    pending_path = _audio(client, ana, pending)
    assert client.post(f"/api/v1/stories/{kept}/publish", headers=auth(admin)).status_code == 200
    response = _delete_account(client, ana, keep_stories=True)
    assert response.status_code == 204, response.text
    read = client.get(f"/api/v1/stories/{kept}")
    assert read.status_code == 200, read.text
    assert read.json()["author_name"] == "Cuenta borrada"
    assert [str(row["id"]) for row in _sql("SELECT id FROM stories")] == [kept]
    assert kept_path.is_file()
    assert not pending_path.exists()


@pytest.mark.parametrize(
    ("consent_by", "expected"),
    [("self", (None, None)), ("narrator", ("José", "abuelo"))],
)
def test_al_dejarlas_el_nombre_propio_se_quita(client: TestClient, consent_by, expected):
    admin = register(client, "admin@example.com")
    ana = register(client, "ana@example.com")
    payload = story(consent_by=consent_by, narrator_deceased=False)
    created = client.post("/api/v1/stories", json=payload, headers=auth(ana))
    assert created.status_code == 201, created.text
    url = f"/api/v1/stories/{created.json()['id']}"
    assert client.post(f"{url}/publish", headers=auth(admin)).status_code == 200
    assert _delete_account(client, ana, keep_stories=True).status_code == 204
    read = client.get(url).json()
    assert (read["narrator_name"], read["narrator_relation"]) == expected


def test_una_sesion_de_cuenta_borrada_puede_leer_lo_publico(auto_client: TestClient):
    register(auto_client, "admin@example.com")
    ana = register(auto_client, "ana@example.com")
    luis = register(auto_client, "luis@example.com")
    story_id = _create(auto_client, luis)
    assert _delete_account(auto_client, ana).status_code == 204
    assert auto_client.get(f"/api/v1/stories/{story_id}", headers=auth(ana)).status_code == 200


# --- El envío de verdad ---


class _Smtp(socketserver.StreamRequestHandler):
    """Lo mínimo de SMTP para recibir un mensaje."""

    def handle(self):
        self.wfile.write(b"220 prueba\r\n")
        while line := self.rfile.readline():
            self.server.commands.append(line.decode().strip())
            verb = line[:4].upper()
            if verb == b"DATA":
                self.wfile.write(b"354 sigue\r\n")
                data = b""
                while (part := self.rfile.readline()) not in (b".\r\n", b""):
                    data += part.removeprefix(b".")
                self.server.messages.append(data)
            if verb == b"QUIT":
                self.wfile.write(b"221 adios\r\n")
                return
            self.wfile.write(b"250 ok\r\n")


def test_el_correo_sale_por_smtp():
    with socketserver.ThreadingTCPServer(("127.0.0.1", 0), _Smtp) as server:
        server.daemon_threads = True
        server.commands, server.messages = [], []
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            settings = Settings(
                smtp_host="127.0.0.1",
                smtp_port=server.server_address[1],
                smtp_user=None,
                smtp_starttls=False,
            )
            Mailer(settings).send("ana@example.com", "Tu código", "El código es ABCD-EFGH\n")
        finally:
            server.shutdown()
    assert any(command.upper().startswith("RCPT TO:<ANA@EXAMPLE.COM>") for command in server.commands)
    message = message_from_bytes(server.messages[0], policy=policy.default)
    assert (message["To"], message["Subject"]) == ("ana@example.com", "Tu código")
    assert "ABCD-EFGH" in message.get_content()
