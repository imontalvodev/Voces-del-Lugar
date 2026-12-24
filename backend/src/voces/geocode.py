import threading
import time

import httpx

from voces.schemas import PlaceHit

_NOMINATIM = "https://nominatim.openstreetmap.org/search"
_USER_AGENT = "VocesDelLugar/0.1 (https://github.com/imontalvodev/Voces-del-Lugar)"
_CACHE_SECONDS = 24 * 60 * 60
_CACHE_MAX = 1000
_MAX_WAIT = 3.0
_MIN_INTERVAL = 1.0

_cache: dict[str, tuple[float, list[PlaceHit]]] = {}
_cache_lock = threading.Lock()
_upstream_lock = threading.Lock()
_last_request: float | None = None


def clear_cache() -> None:
    global _last_request
    with _cache_lock:
        _cache.clear()
    with _upstream_lock:
        _last_request = None


def _cached(key: str) -> list[PlaceHit] | None:
    with _cache_lock:
        entry = _cache.get(key)
        if entry is None:
            return None
        expires, hits = entry
        if time.monotonic() >= expires:
            del _cache[key]
            return None
        return list(hits)


def _store(key: str, hits: list[PlaceHit]) -> None:
    with _cache_lock:
        _cache.pop(key, None)
        while len(_cache) >= _CACHE_MAX:
            del _cache[next(iter(_cache))]
        _cache[key] = (time.monotonic() + _CACHE_SECONDS, list(hits))


def search_places(query: str, client: httpx.Client) -> list[PlaceHit]:
    text = query.strip()
    if len(text) < 2:
        raise ValueError("Escribe al menos dos letras")
    key = " ".join(text.split()).casefold()
    hits = _cached(key)
    if hits is not None:
        return hits
    # Quien espera ocupa un hilo de la API: con mucha cola, mejor decirlo.
    if not _upstream_lock.acquire(timeout=_MAX_WAIT):
        raise httpx.PoolTimeout("Demasiadas búsquedas a la vez")
    try:
        # Otro hilo puede haber buscado lo mismo mientras esperábamos.
        hits = _cached(key)
        if hits is None:
            hits = _ask_nominatim(text, client)
            _store(key, hits)
    finally:
        _upstream_lock.release()
    return hits


def _ask_nominatim(text: str, client: httpx.Client) -> list[PlaceHit]:
    global _last_request
    if _last_request is not None:
        wait = _last_request + _MIN_INTERVAL - time.monotonic()
        if wait > 0:
            time.sleep(wait)
    _last_request = time.monotonic()
    response = client.get(
        _NOMINATIM,
        params={
            "q": text,
            "format": "jsonv2",
            "limit": "5",
            "accept-language": "es",
            # Prefiere España sin descartar lo de fuera.
            "viewbox": "-18.3,43.9,4.5,27.5",
        },
        headers={"User-Agent": _USER_AGENT},
    )
    response.raise_for_status()
    hits: list[PlaceHit] = []
    for row in response.json()[:5]:
        hits.append(
            PlaceHit(
                label=row["display_name"],
                latitude=float(row["lat"]),
                longitude=float(row["lon"]),
                kind=row.get("addresstype"),
            )
        )
    return hits
