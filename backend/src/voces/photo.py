import resource
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageOps

# Las fotos se vuelven a codificar siempre: así no sale EXIF, GPS ni nada de lo que traían.

MAKE_BYTES = 1024 * 1024 * 1024
MAKE_SECONDS = 15
MAX_PIXELS = 60_000_000
MAX_PIXELS_WHOLE = 40_000_000
MAX_SIDE = 1600
QUALITY = 82


def make(source: Path, target: Path) -> tuple[int, int] | None:
    """Deja en target un JPEG limpio y da ancho y alto, o None si no es una foto que se pueda ver.

    Se hace en un proceso aparte con memoria y tiempo contados, como al mirar el audio.
    """
    try:
        done = subprocess.run(
            [sys.executable, "-I", __file__, str(source), str(target)],
            capture_output=True,
            timeout=MAKE_SECONDS,
            check=True,
        )
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return None
    width, _, height = done.stdout.decode().strip().partition(" ")
    return (int(width), int(height)) if height else None


def _make(source: Path, target: Path) -> tuple[int, int]:
    with Image.open(source, formats=("JPEG", "PNG", "WEBP")) as image:
        # Al abrir solo se ha leído la cabecera.
        limit = MAX_PIXELS_WHOLE if image.format in ("PNG", "WEBP") else MAX_PIXELS
        if image.width * image.height > limit:
            raise ValueError("demasiados píxeles")
        scale = min(1, MAX_SIDE / max(image.size))
        # Solo afecta a los JPEG: se decodifican ya reducidos.
        image.draft("RGB", (round(image.width * scale), round(image.height * scale)))
        upright = ImageOps.exif_transpose(image)
        if upright.has_transparency_data:
            layer = upright.convert("RGBA")
            flat = Image.new("RGB", layer.size, "white")
            flat.paste(layer, mask=layer)
        else:
            flat = upright.convert("RGB")
        flat.thumbnail((MAX_SIDE, MAX_SIDE))
        # Pillow copiaría el comentario del original si siguiera aquí.
        flat.info = {}
        flat.save(target, "JPEG", quality=QUALITY, progressive=True)
        return flat.size


if __name__ == "__main__":
    resource.setrlimit(resource.RLIMIT_AS, (MAKE_BYTES, MAKE_BYTES))
    print(*_make(Path(sys.argv[1]), Path(sys.argv[2])))
