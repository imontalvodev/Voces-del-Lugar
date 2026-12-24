# ADR-006: Autenticación y corte del MVP

## Contexto

Fase 1 necesita que una persona entre, deje una historia (texto o audio) anclada a un punto, y que otra la vea en el mapa. ADR-003 ya exige `author_id` y un estado de moderación. Faltaba decidir cómo se demuestra quién es el autor.

## Decisión

- **Cuenta**: email y contraseña. La contraseña se guarda solo como hash bcrypt.
- **Sesión**: JWT de acceso en la cabecera `Authorization: Bearer`, válido 7 días. No hay cookies.
- **Lectura pública**: el mapa y el detalle de una historia `published` no piden cuenta.
- **Escritura**: hace falta cuenta. La historia nace en `pending_review`.
- **Moderación**: `curator` y `admin` pueden pasar una historia a `published` o `rejected`. Al principio, la primera cuenta de una base vacía quedaba como `admin`; desde diciembre de 2026 el rol se da en el servidor con `python -m voces.admin`, para que nadie se quede con una instancia recién abierta por registrarse antes.
- **Mapa**: la app usa `flutter_map` (el dibujo, desde diciembre de 2026, en el [ADR-007](ADR-007-el-mapa-es-la-app.md)). La API filtra por el recuadro visible (`west`, `south`, `east`, `north`) y también ofrece proximidad por radio.
- **Audio**: se sube a disco local (`storage_key` relativo). `processing_status` queda en `done`. La cola (Celery, RQ o arq) no entra en este corte; el campo ya existe para cuando haya transcodificado.
- **Publicar** exige consentimiento guardado y, además, texto en `body` o un audio.

## Consecuencias

- Cualquier cliente (la app Flutter, un curl) habla con `/api/v1`. El esquema OpenAPI sale de FastAPI en `/docs`.
- El secreto JWT y la ruta de media vienen de variables de entorno, no del repositorio.
