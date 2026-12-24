import math
import time
from collections import deque
from ipaddress import IPv6Address, ip_address
from threading import Lock

from fastapi import HTTPException, Request, status

ALL: list["RateLimiter"] = []
MAX_KEYS = 10_000


class RateLimiter:
    """Ventana deslizante en memoria: como mucho `times` intentos cada `seconds` por clave."""

    def __init__(self, times: int, seconds: float) -> None:
        self.times = times
        self.seconds = seconds
        self._hits: dict[str, deque[float]] = {}
        self._lock = Lock()
        self._next_purge = 0.0
        ALL.append(self)

    def check(self, key: str) -> None:
        with self._lock:
            now = time.monotonic()
            limit = now - self.seconds
            if now >= self._next_purge:
                self._hits = {k: v for k, v in self._hits.items() if v[-1] > limit}
                self._next_purge = now + self.seconds
            if key not in self._hits and len(self._hits) >= MAX_KEYS:
                # Lleno: sale la clave más antigua.
                del self._hits[next(iter(self._hits))]
            hits = self._hits.setdefault(key, deque())
            while hits and hits[0] <= limit:
                hits.popleft()
            if len(hits) >= self.times:
                raise HTTPException(
                    status.HTTP_429_TOO_MANY_REQUESTS,
                    "Demasiados intentos. Espera unos minutos y prueba otra vez.",
                    headers={"Retry-After": str(max(1, math.ceil(hits[0] - limit)))},
                )
            hits.append(now)

    def reset(self) -> None:
        with self._lock:
            self._hits.clear()


def reset_all() -> None:
    for limiter in ALL:
        limiter.reset()


def client_ip(request: Request) -> str:
    if not request.client:
        return "desconocida"
    try:
        address = ip_address(request.client.host)
    except ValueError:
        return request.client.host
    if address.version == 4:
        return str(address)
    if address.ipv4_mapped:
        return str(address.ipv4_mapped)
    return str(IPv6Address(int(address) >> 64 << 64))
