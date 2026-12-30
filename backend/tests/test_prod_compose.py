import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_el_compose_publico_no_abre_la_base_ni_la_api():
    text = (ROOT / "docker-compose.prod.yml").read_text()
    assert "5432" not in text
    assert "8001" not in text
    assert "context: ./apps/flutter" in text
    assert "VOCES_ENV" in text
    caddy = (ROOT / "apps" / "flutter" / "Caddyfile").read_text()
    assert "reverse_proxy api:8000" in caddy


def test_el_proxy_deja_pasar_audios_y_fotos_grandes():
    caddyfile = (ROOT / "apps/flutter/Caddyfile").read_text()
    patron = re.search(
        r"@ficheros path_regexp (\S+)\n\thandle @ficheros \{\n\t\trequest_body \{\n\t\t\tmax_size 27MiB",
        caddyfile,
    )
    assert patron
    for ruta in ("audio", "photos/0b8f7c1e"):
        assert re.search(patron[1], f"/api/v1/stories/5d081/{ruta}")
    assert not re.search(patron[1], "/api/v1/stories/5d081/withdraw")
