# ADR-009: Personas, fotos y búsqueda

**Estado:** aceptada (diciembre de 2026)

## Decisiones

- **Persona = quien cuenta, dentro de una cuenta.** Se reconoce por nombre y
  parentesco («José, mi abuelo» no es «José, un vecino»). Dos cuentas con el
  mismo nombre tienen personas distintas: juntar a dos desconocidos que se
  llaman igual es peor que tenerlos separados. No hay ficha que rellenar.
- **Fotos sin datos ocultos.** El servidor las vuelve a crear a 1600 px y tira
  todo lo demás: muchas llevan dentro el punto exacto donde se hicieron. Se
  abren en un proceso aparte con memoria y tiempo contados.
- **Nadie mira las fotos antes de publicarse,** y una regla fija no sabe qué
  sale en ellas. A cambio, un solo aviso con cuenta por insultos o datos
  privados esconde la historia si tiene fotos.
- **Búsqueda con PostgreSQL,** sin otro servicio: sin acentos, con plurales y
  con la última palabra a medias. Une el texto con el nombre del sitio, así que
  recorre las historias publicadas en cada consulta. Sirve para miles; con
  decenas de miles habrá que guardar el sitio en el índice.
- **Época y tipo se filtran en el móvil,** sobre lo que ya hay en el mapa.
