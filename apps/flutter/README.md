# App

Flutter 3, un solo código para Android, iOS y web (Android e iOS primero). El mapa es la portada: `flutter_map` con MapLibre y datos de OpenFreeMap ([ADR-007](../../docs/ADR-007-el-mapa-es-la-app.md)).

```bash
flutter run -d emulator-5554 --dart-define=API_BASE=http://10.0.2.2:8001   # Android
flutter run -d web-server --web-port 8080 --dart-define=API_BASE=http://localhost:8001
```

La API tiene que estar en marcha. Quien no tiene cuenta puede leer y escuchar; para dejar una historia hay que entrar, y la app lo pide al guardar sin perder lo contado.

## Qué se puede hacer

- **Bienvenida** (solo la primera vez): «¿Cómo lees mejor?» con Normal, Grande o Muy grande.
- **Mapa**: la portada. Cada historia es la cosa que eligió quien la contó (pan, campana, tren…). Debajo, la barra de años: se toca, se arrastra o se mueve con las flechas, y las historias de otras épocas quedan en gris. Buscar un sitio o una historia, ir a donde estás, ver la lista y contar algo en un punto. El mapa recuerda dónde se dejó.
- **Historia**: la cosa y su época en grande, reproductor (±10 s y velocidad), lo que cuenta, fotos, licencia en lenguaje llano y enlace. Quien la subió la corrige en revisión; quien modera la publica, la rechaza o la retira.
- **Persona**: todo lo que ha contado alguien, con su mapa.
- **Contar**: seis pasos cortos (Sitio, Cosa, Cuándo, Historia, Quién y Permiso) y «Gracias». Grabar, escribir o subir un audio, y fotos. El borrador se guarda en el dispositivo; Atrás vuelve al paso anterior. Si falla una subida, el reintento no repite la historia.
- **Cuenta**: entrar o crear cuenta, el rol, el tamaño de letra y lo que has dejado con su sello.
- **Por revisar** (quien modera): la cola de la más antigua a la más nueva y la revisión de cada historia.

No hay barra de secciones: Contar y Cuenta se abren encima del mapa. Las direcciones `/contar/…`, `/cuenta`, `/revisar`, `/historia/<id>` y `/persona/<id>` abren su pantalla.

Sin `--dart-define=API_BASE`, en web la API se busca en el puerto 8001 de la máquina que sirve la app.

## Interfaz

El porqué está en el [ADR-010](../../docs/ADR-010-cosas-y-barra-de-anos.md). Claro por defecto y oscuro si el sistema lo está, con el tamaño de letra del sistema multiplicado por el ajuste propio.

- `lib/theme/`: colores (`vdl_colors.dart`), letra y formas (`vdl_theme.dart`) y el ajuste de tamaño de letra (`letra.dart`).
- `assets/fonts/`: Gabarito, empaquetada con su licencia OFL. Ninguna letra se pide por red.
- `lib/ui/cosas.dart`: los 24 dibujos. Para añadir uno hay que ponerlo también en `SYMBOLS` (`backend/src/voces/schemas.py`).
- `lib/ui/barra_anos.dart`, `chinchetas.dart` y `estilo_mapa.dart`: lo que se ve en el mapa.
- `lib/ui/placa.dart`: todo lo que se pulsa.
- `lib/navegacion.dart`: secciones y rutas. `lib/borrador.dart`: el borrador de «Contar».

Nada de blur, sombras difusas ni animaciones continuas: las sombras son secas y todo respeta la preferencia de reducir movimiento.
