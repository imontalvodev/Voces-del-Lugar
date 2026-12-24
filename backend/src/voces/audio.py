from pathlib import Path

from mutagen.aac import AAC
from mutagen.mp3 import MP3
from mutagen.mp4 import MP4
from mutagen.oggopus import OggOpus
from mutagen.oggvorbis import OggVorbis
from mutagen.wave import WAVE


def probe(path: Path) -> tuple[str, int] | None:
    """Extensión y segundos según el contenido, o None si no es un audio que se oiga."""
    with path.open("rb") as source:
        header = source.read(12)
    for extension, kind in _candidates(header):
        try:
            info = getattr(kind(path), "info", None)
        except Exception:
            # Con ficheros rotos mutagen no falla siempre con sus propios errores.
            continue
        length = getattr(info, "length", 0) or 0
        # «sketchy»: mutagen no ha encontrado tramas MPEG seguidas que lo confirmen.
        if length > 0 and not getattr(info, "sketchy", False):
            return extension, max(1, round(length))
    return None


def _candidates(header: bytes) -> list[tuple[str, type]]:
    # mutagen.File se guía también por el nombre; aquí solo cuentan los primeros bytes.
    if header[:4] == b"RIFF" and header[8:12] == b"WAVE":
        return [(".wav", WAVE)]
    if header[:4] == b"OggS":
        return [(".ogg", OggOpus), (".ogg", OggVorbis)]
    if header[4:8] == b"ftyp":
        return [(".m4a", MP4)]
    if header[:4] == b"ADIF" or (len(header) > 1 and header[0] == 0xFF and header[1] & 0xF6 == 0xF0):
        return [(".aac", AAC)]
    if header[:3] == b"ID3" or (len(header) > 1 and header[0] == 0xFF and header[1] & 0xE0 == 0xE0):
        return [(".mp3", MP3)]
    return []
