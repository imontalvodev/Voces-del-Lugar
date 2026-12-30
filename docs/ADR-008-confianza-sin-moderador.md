# ADR-008: Confianza sin nadie mirando la cola

**Estado:** aceptada (diciembre de 2026)

## Contexto

Las historias hablan de personas reales, muchas fallecidas. Nadie va a revisar
la cola a diario, así que las reglas tienen que proteger por sí solas, y ante
la duda esconder antes que enseñar.

## Decisiones

- **Denuncias.** Vale sin cuenta. Tres desde conexiones distintas esconden la
  historia. Una petición de la familia hecha con cuenta la esconde al momento,
  salvo que un moderador ya la haya revisado. De la IP solo se guarda una huella.
- **Lo escondido no vuelve solo.** Corregir una historia denunciada, o retirada
  por un moderador, no la publica: la decide un moderador cuando quiera mirar.
- **Quien la contó manda.** Puede retirarla y volver a publicarla, o borrarla
  para siempre con su audio.
- **Zona aproximada.** El punto se redondea a 0,01° en el móvil y otra vez en
  el servidor: el exacto no se guarda en ningún sitio. Se redondea siempre
  igual para que varias historias no permitan calcular el punto real. El
  círculo de 800 m contiene siempre el sitio verdadero.
- **Borrar la cuenta.** Se elige entre borrar todo o dejar lo publicado a
  nombre de «Cuenta borrada».
- **Recuperar la contraseña** con un código por correo, no con un enlace: sirve
  igual en web y Android sin tener dominio. Cambiarla cierra las demás sesiones.

## Consecuencias

- Una persona con cuenta puede esconder historias ajenas diciendo que es de la
  familia. Se acepta: es reversible, y dejar a la vista lo que duele no lo es.
- Sin moderador, una historia denunciada se queda escondida.
- Quien no tenga cuenta y pida retirar algo solo deja aviso; tiene además el
  contacto de la página de Privacidad.
- Lo borrado deja apuntado solo su identificador, para que un móvil que reintenta
  no lo vuelva a publicar. Quien quiera colar otra vez el mismo texto puede
  mandarlo como historia nueva: tendría que volver a denunciarse.
- El código de recuperación es el mismo mientras vive, aunque se pida varias
  veces: si no, cualquiera podría anular el de otra persona pidiéndolo sin parar.
