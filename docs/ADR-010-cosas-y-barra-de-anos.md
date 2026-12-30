# ADR-010: Cosas en el mapa y barra de años

## Contexto

Las chinchetas por tipo (anécdota, oficio, leyenda…) no decían nada de cada historia, y clasificar la suya era la pregunta que menos entendía quien la contaba. La época, que es lo que más se busca, estaba escondida en un filtro.

## Decisión

- **Cada historia se ve como una cosa** que elige quien la cuenta: 24 dibujos propios (`lib/ui/cosas.dart`). Sustituye al tipo en toda la app.
- **La API guarda la cosa en `symbol`** y valida la lista. La base no, para añadir dibujos sin migrar. Si no llega, toca una según el tipo, por las versiones antiguas de la app. `category` sigue en la API, pero la app ya no la usa.
- **La barra de años está siempre a la vista** y cuenta las historias de la zona por década. Lo anterior a 1940 va junto. Las que no tienen fecha tienen su botón.
- **Al elegir una época, las demás quedan en gris.** El mapa se aleja o se desplaza solo si alguna de las elegidas no se ve; nunca se acerca.
- **Contar pasa de cuatro a seis pasos,** cada uno con una sola pregunta. El permiso sigue en su propia pantalla: es lo que da derecho a publicar.
- Letra Gabarito; colores azul tinta y arena. Sustituye a lo dicho sobre chinchetas por tipo en el ADR-007 y sobre filtros en el ADR-009.

## Consecuencias

- Un dibujo nuevo se añade en dos sitios: la app y `SYMBOLS`. Una prueba avisa si la lista de la app cambia.
- Una app antigua que reciba una cosa que no conoce la enseña como un libro.
- La migración `008` hace obligatoria la columna `symbol`: la API anterior no puede crear historias con ella aplicada.
- Una publicada no admite cambios. Si se corrige tras un envío a medias, la app la retira, la cambia y la vuelve a publicar; mientras tanto no está en el mapa.
- El año admite desde 1000, porque hay leyendas. En el mapa todo lo anterior a 1940 va junto.
