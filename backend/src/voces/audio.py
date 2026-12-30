import resource
import subprocess
import sys
from collections.abc import Callable
from functools import partial
from io import BytesIO
from pathlib import Path

from mutagen import StreamInfo
from mutagen.aac import AACInfo
from mutagen.mp3 import MPEGInfo
from mutagen.mp4 import Atoms, MP4Info
from mutagen.oggopus import OggOpusInfo
from mutagen.oggvorbis import OggVorbisInfo
from mutagen.wave import WaveStreamInfo

# Solo se lee la información del audio, nunca las etiquetas: mutagen descomprime
# sin límite las de ID3 y un archivo pequeño puede ocupar cientos de megas.

PROBE_BYTES = 256 * 1024 * 1024
PROBE_SECONDS = 10


def probe(path: Path) -> tuple[str, int] | None:
    """Extensión y segundos según el contenido, o None si no es un audio que se oiga.

    Se mira en un proceso aparte con memoria y tiempo contados: un archivo
    pequeño y trucado puede pedir cientos de MB al leerlo.
    """
    try:
        done = subprocess.run(
            [sys.executable, "-I", __file__, str(path)],
            capture_output=True,
            timeout=PROBE_SECONDS,
            check=True,
        )
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return None
    extension, _, seconds = done.stdout.decode().strip().partition(" ")
    return (extension, int(seconds)) if seconds else None


def _probe(path: Path) -> tuple[str, int] | None:
    """Extensión y segundos según el contenido, o None si no es un audio que se oiga."""
    # En memoria, leer un tamaño declarado en falso no reserva más de lo que hay.
    source = BytesIO(path.read_bytes())
    header = source.read(12)
    for extension, read_info in _candidates(header):
        source.seek(0)
        try:
            info = read_info(source)
        except Exception:
            # Con ficheros rotos mutagen no falla siempre con sus propios errores.
            continue
        length = getattr(info, "length", 0) or 0
        # «sketchy»: mutagen no ha encontrado tramas MPEG seguidas que lo confirmen.
        if length > 0 and not getattr(info, "sketchy", False):
            return extension, max(1, round(length))
    return None


def _candidates(header: bytes) -> list[tuple[str, Callable[[BytesIO], StreamInfo]]]:
    # mutagen.File se guía también por el nombre; aquí solo cuentan los primeros bytes.
    if header[:4] == b"RIFF" and header[8:12] == b"WAVE":
        return [(".wav", WaveStreamInfo)]
    if header[:4] == b"OggS":
        return [(".ogg", partial(_ogg_info, OggOpusInfo)), (".ogg", partial(_ogg_info, OggVorbisInfo))]
    if header[4:8] == b"ftyp":
        return [(".m4a", _mp4_info)]
    if header[:4] == b"ADIF" or (len(header) > 1 and header[0] == 0xFF and header[1] & 0xF6 == 0xF0):
        return [(".aac", AACInfo)]
    if header[:3] == b"ID3" or (len(header) > 1 and header[0] == 0xFF and header[1] & 0xE0 == 0xE0):
        return [(".mp3", _mp3_info)]
    return []


def _ogg_info(kind: type, source: BytesIO) -> StreamInfo:
    info = kind(source)
    # La duración sale de la última página.
    info._post_tags(source)
    return info


def _mp4_info(source: BytesIO) -> StreamInfo:
    info = MP4Info()
    info.load(Atoms(source), source)
    return info


def _mp3_info(source: BytesIO) -> StreamInfo:
    return MPEGInfo(source, _id3_end(source))


def _id3_end(source: BytesIO) -> int:
    """Posición tras las cabeceras ID3v2 del principio, según el tamaño que declaran."""
    total = source.seek(0, 2)
    offset = 0
    while offset < total:
        source.seek(offset)
        header = source.read(10)
        if len(header) < 10 or header[:3] != b"ID3":
            break
        size = 0
        for byte in header[6:]:
            size = (size << 7) | (byte & 0x7F)
        footer = 10 if header[5] & 0x10 else 0
        offset = min(total, offset + 10 + size + footer)
    return offset


if __name__ == "__main__":
    resource.setrlimit(resource.RLIMIT_AS, (PROBE_BYTES, PROBE_BYTES))
    found = _probe(Path(sys.argv[1]))
    if found:
        print(*found)
