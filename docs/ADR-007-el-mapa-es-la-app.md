# ADR-007: El mapa es la app

## Contexto

La app abría en una portada con lista y dejaba el mapa en otra sección. Lo que la distingue es dónde pasó cada historia, y pasa en pueblos, ciudades y cualquier sitio. Además usaba las teselas públicas de OpenStreetMap, que no están pensadas para una app con mucho uso y obligan a su dibujo.

## Decisión

- **El mapa ocupa toda la pantalla y es la única portada.** No hay barra de secciones: Contar y Cuenta se abren encima. La lista está en la hoja que sube desde abajo (en el ordenador, un panel a la izquierda).
- **Chinchetas por tipo**, con color y dibujo. Las que no caben se juntan en un círculo con el recuento. Se agrupan en la app (`lib/ui/chinchetas.dart`).
- **El sitio se marca moviendo el mapa** bajo una chincheta fija.
- **Mapa vectorial con estilo propio** (`lib/ui/estilo_mapa.dart`), en claro y oscuro. Los datos vienen de OpenFreeMap: gratis y sin clave. `flutter_map` sigue llevando la cámara y las chinchetas; MapLibre solo dibuja el fondo (`lib/ui/fondo_mapa.dart`).
- La identidad «Placa y registro» (`docs/rediseno/`) queda sustituida.

## Consecuencias

- Android 7 (API 24) como mínimo; en la web, un navegador con WebGL 2.
- La primera visita a la web descarga el motor del mapa (unos 2,8 MB) desde jsDelivr. Se puede servir desde casa.
- OpenFreeMap no garantiza que esté siempre disponible. Si falla, siguen funcionando las chinchetas y las listas, sin calles debajo. Se puede alojar una copia propia cambiando la dirección en `estilo_mapa.dart`.
- Es obligatorio enseñar «© OpenMapTiles © OpenStreetMap» en cada mapa.
