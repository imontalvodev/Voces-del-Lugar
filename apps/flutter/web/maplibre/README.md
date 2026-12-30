# Motor del mapa (MapLibre)

Copia sin cambios de `@maplibre/native-ffi` (carpeta `dist`) y
`@maplibre/native-ffi-runtime-webgl`, de npm. Se sirve desde la propia web
porque Firefox no deja abrir un worker de otro dominio: con el CDN que el
paquete usa por defecto, el mapa sale sin calles.

La versión tiene que ser la de `maplibre_native_ffi` en `pubspec.lock`. Al
actualizar el paquete, baja los dos `.tgz` de npm, cambia la carpeta y la ruta
de `web/index.html`. `test/motor_mapa_test.dart` avisa si no coinciden.
