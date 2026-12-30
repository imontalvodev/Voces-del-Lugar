# Cambios

Lo que cambia para quien usa la app o la despliega. El porqué de cada decisión está en los ADR de [`docs/`](./docs/).

## Sin publicar

Todo lo de esta sección está en la rama `nueva-imagen`, encima de `develop`.

### La app

- **El mapa es la app.** Ocupa toda la pantalla; Contar y Cuenta se abren encima ([ADR-007](./docs/ADR-007-el-mapa-es-la-app.md)).
- **Cosas en vez de tipos.** Cada historia se ve como el objeto que elige quien la cuenta, entre 24 ([ADR-010](./docs/ADR-010-cosas-y-barra-de-anos.md)).
- **Barra de años** siempre a la vista. Al elegir una época, las demás historias quedan en gris y el mapa se recoloca si alguna no se ve.
- **Contar en seis pasos:** sitio, cosa, cuándo, historia, quién y permiso.
- **Fotos** (hasta seis por historia), **página de cada persona** y **búsqueda** de historias y sitios ([ADR-009](./docs/ADR-009-personas-fotos-y-busqueda.md)).
- **Solo la zona:** quien cuenta puede enseñar un círculo en vez del punto. El exacto no se guarda.
- **Retirar, recuperar o borrar** una historia propia, borrar la cuenta y recuperar la contraseña.
- **Avisos** sin servicios de Google, con UnifiedPush.
- Imagen nueva: letra Gabarito, colores e icono, en claro y en oscuro.
- Las fotos se pueden abrir y pasar con ratón, teclado y lector de pantalla.

### Moderación

- Las historias se publican solas si pasan unas reglas fijas; las que no, esperan en una cola ([ADR-008](./docs/ADR-008-confianza-sin-moderador.md)).
- Denuncias sin cuenta. Tres desde conexiones distintas esconden la historia.

### Reintentos y privacidad

- Si un envío se queda a medias y después se cambia algo, la historia ya publicada se retira, se corrige y se vuelve a publicar. Antes podía seguir a la vista el sitio exacto aunque se eligiera «solo la zona».
- Un reintento ya no borra fotos subidas. Solo se borran las que se quitan a mano.
- «Salir y borrar» quita también lo que ya se hubiera publicado.
- El permiso para publicar vale solo para la persona que lo dio: si cambia quién la cuenta, se vuelve a pedir.
- Si la historia ya no existe en el servidor, se puede guardar como nueva.

### Para quien despliega

- Migraciones hasta la `008`. La `008` añade `stories.symbol`, obligatoria, y la rellena según el tipo. **Una API anterior no puede crear historias con ella aplicada:** no hay que tener las dos versiones a la vez sobre la misma base.
- `decade_approx` admite desde el año 1000 (antes, 1800).
- Un `PUT` sin `symbol` conserva la que tenía la historia.

### Pendiente antes de publicar

- Probar en un teléfono real y con un lector de pantalla de verdad.
- Firma de la app de Android y conexión solo por HTTPS (hoy el manifiesto admite HTTP para las pruebas).
- Dominio, servidor, correo, copias de seguridad con restauración probada y revisión de los textos legales.
- La versión de iOS no se ha compilado ni probado.
