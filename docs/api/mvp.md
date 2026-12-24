# API del MVP

Base: `/api/v1`. Esquema interactivo: `/docs` cuando la API está en marcha.

| Método | Ruta | Quién | Qué hace |
|---|---|---|---|
| POST | `/auth/register` | cualquiera | Crea la cuenta, siempre `contributor`. El rol se cambia en el servidor con `python -m voces.admin <email> [admin\|curator\|contributor]`. 10 altas por hora y por IP (`429`). |
| POST | `/auth/login` | cualquiera | Devuelve un JWT. 10 intentos cada 15 minutos por IP y email (`429` con `Retry-After`). |
| GET | `/auth/me` | cuenta | Perfil y rol. |
| GET | `/stories/map?west&south&east&north[&limit]` | cualquiera | Historias `published` dentro del recuadro, en grados. Lo que se sale de ±180/±90 se recorta, así que el mundo entero vale. Las más recientes primero; `limit` de 1 a 1000, 200 por defecto. |
| GET | `/stories/nearby?lat&lng&radius_m` | cualquiera | Historias `published` a menos de `radius_m` metros (máximo 50000). |
| GET | `/geocode?q=` | cualquiera | Hasta 5 lugares (`label`, `latitude`, `longitude` y `kind`, el tipo según OpenStreetMap: `city`, `village`, `province`…) para centrar el mapa. `q` tiene al menos 2 letras. |
| GET | `/stories/mine` | cuenta | Historias de quien llama, en cualquier estado. |
| GET | `/stories/review` | `curator` o `admin` | Historias `pending_review` listas para mirar (no las que esperan su audio), de la más antigua a la más nueva. |
| GET | `/stories/{id}` | cualquiera si está publicada; si no, solo su autor o un moderador | Detalle, lugar, media y licencia. |
| POST | `/stories` | cuenta | Crea lugar e historia. Pasa por el filtro (ver abajo): `422` si es basura, `published` si pasa y tiene texto, `pending_review` si no. `narrator_consent` tiene que ser `true`. |
| PUT | `/stories/{id}` | cuenta | Lo mismo con un id (uuid) que elige la app, para poder repetir el envío sin duplicar. Si sigue en `pending_review`, la reemplaza entera; si ya no, la devuelve sin cambiarla. `404` si es de otra cuenta. |
| PATCH | `/stories/{id}` | autor, solo en `pending_review` | Corrige título, texto, nombre y parentesco. Solo cambia lo que se envía; el título no puede quedar vacío (422) y el resto en blanco se guarda vacío. `422` si lo corregido es basura. Después vuelve a pasar el filtro: si ya no hay motivo, se publica sola. |
| POST | `/stories/{id}/audio` | autor | Adjunta un audio (`multipart`, campo `file`). Si la historia lo esperaba, se publica (o pasa a revisión sin publicación automática). Una publicada sin audio admite uno; en `pending_review`, uno nuevo reemplaza al anterior. Se mira el contenido, no el tipo declarado: mp3, m4a, aac, ogg, opus o wav, hasta 25 MB (`413`) y 1 GB por cuenta. |
| POST | `/stories/{id}/publish` | `curator` o `admin` | Publica si hay texto o audio. |
| POST | `/stories/{id}/reject` | `curator` o `admin` | Marca `rejected`. |
| POST | `/stories/{id}/unpublish` | `curator` o `admin` | Vuelve a `pending_review` con motivo `unpublished` y desaparece del mapa. |
| GET | `/media/{id}` | igual que el detalle de la historia | El archivo. |
| GET | `/push/config` | cualquiera | `vapid_public_key` para registrar UnifiedPush, o `null`. |
| PUT | `/push/devices` | cuenta | Guarda este dispositivo: `platform` `webpush` (UnifiedPush: `endpoint` https público, `p256dh`, `auth`) o `apns` (`endpoint` = token). Si ya era de otra cuenta, pasa a esta. `204`. |
| DELETE | `/push/devices?endpoint=` | cuenta | Lo quita, por ejemplo al cerrar sesión. `204`. |
| GET, PATCH | `/push/prefs` | cuenta | `notify_own` (lo mío se publica o se rechaza) y `notify_review` (hay algo por revisar; solo llega a `curator` y `admin`). Los dos empiezan en `true`. |
| GET, POST | `/push/places` | cuenta | Sitios vigilados: `name`, `latitude`, `longitude`, `radius_m` (200 a 20000, 2000 por defecto). Hasta 20. |
| DELETE | `/push/places/{id}` | cuenta | Deja de vigilar ese sitio. `204`. |

Licencias aceptadas en el cuerpo: `CC-BY-SA-4.0` (por defecto), `CC-BY-4.0`, `CC0-1.0`.

## Historia en las respuestas

Todas las rutas que devuelven historias (`map`, `nearby`, `mine`, `review`, el detalle y las acciones de moderación) usan la misma forma. Campos que conviene conocer:

| Campo | Qué es |
|---|---|
| `number` | Número de ficha, correlativo y único. La app lo pinta como «Nº 0142». Las historias anteriores a este campo se numeraron por fecha de creación. |
| `author_name` | Nombre visible (`display_name`) de la cuenta que subió la historia, junto a `author_id`. La ficha lo enseña como «Recogida por». |
| `review_reason` | Por qué sigue en `pending_review`, o `null`. `awaiting_media`: espera su audio. `link`, `contact`, `language`: el filtro la apartó por un enlace, un email o teléfono, o palabras malsonantes (`many` solo queda en historias antiguas). `unpublished`: la retiró un moderador. La app pone las palabras. |

## Filtro y publicación automática

No hay moderadores a tiempo completo. Al crear, al corregir y al llegar el audio, `settle` (en `voces/stories.py`) decide con las reglas de `voces/moderation.py` sobre todo el texto que se ve: título, texto, transcripción, narrador, parentesco, idioma y lugar.

- **Basura obvia** (letras repetidas, palabras sin vocales, casi sin letras, título vacío): `422` con un mensaje para quien escribe, y no se guarda.
- **Dudosa** (enlaces, email o teléfono, palabras malsonantes): queda en `pending_review` con su `review_reason`. La app dice al autor qué cambiar y, al corregirlo, se publica sola. Nadie tiene que mirarla.
- **Demasiadas**: 5 historias al día la primera semana de una cuenta y 20 después (`429`).
- **Retirada por moderación**: no vuelve sola aunque se corrija.
- **Lo demás** se publica al momento. Si solo lleva audio, se publica cuando llega el audio; el audio no se puede leer y pasa tal cual.

`AUTO_PUBLISH=false` vuelve a la revisión a mano de todo: el filtro de basura sigue y nada se publica solo.

## Avisos push

Sin Google: Android recibe por UnifiedPush (la app necesita un distribuidor, como ntfy) y iOS por APNs. Cada aviso lleva `kind`, `story_id`, `title` y `body`; por UnifiedPush va como JSON cifrado (RFC 8291) y firmado con VAPID si hay `VAPID_PRIVATE_KEY`.

| `kind` | A quién | Cuándo |
|---|---|---|
| `published` | autor con `notify_own` | Un moderador publica su historia. Si se publica sola no hace falta: lo ve al guardar. |
| `rejected` | autor con `notify_own` | Un moderador la rechaza. |
| `review` | `curator` y `admin` con `notify_review`, menos el autor | Una historia queda en revisión lista para mirar. |
| `nearby` | quien vigila un sitio a menos de `radius_m`, menos el autor | Se publica una historia, a mano o sola. |

Los avisos salen después de responder. Si el servicio responde `404` o `410` (o APNs dice `BadDeviceToken`), el dispositivo se borra.
