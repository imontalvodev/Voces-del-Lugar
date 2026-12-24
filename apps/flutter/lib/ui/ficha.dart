import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/story_format.dart';
import 'package:voces/story_format.dart' as formato show contadaPor;
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/sello.dart';

/// Ficha de historia: fila de lista ([compacta]) o caja con el lugar. Toda la
/// ficha es un único botón.
class FichaHistoria extends StatelessWidget {
  const FichaHistoria({
    super.key,
    required this.titulo,
    required this.lugar,
    required this.categoria,
    required this.contadaPor,
    required this.onTap,
    this.pueblo,
    this.epoca,
    this.duracionAudio,
    this.sello,
    this.compacta = false,
    this.conSitio = false,
    this.extra,
  });

  /// La ficha de una historia de la API. Sin duración conocida, el audio
  /// se anuncia sin tiempo.
  factory FichaHistoria.de(
    StoryPin h, {
    Key? key,
    required VoidCallback? onTap,
    EstadoSello? sello,
    bool compacta = false,
    bool conSitio = false,
    Widget? extra,
  }) {
    return FichaHistoria(
      key: key,
      titulo: h.title,
      lugar: h.placeName,
      categoria: h.category,
      epoca: decadeLabel(h.decade),
      contadaPor: formato.contadaPor(h.narratorName, h.narratorRelation, deceased: h.narratorDeceased),
      duracionAudio: h.hasAudio ? (duracionCorta(h.segundosAudio) ?? '') : null,
      sello: sello,
      compacta: compacta,
      conSitio: conSitio,
      extra: extra,
      onTap: onTap,
    );
  }

  final String titulo;
  final String lugar;
  final String? pueblo;
  final String categoria;
  final String? epoca;

  /// «Carmen Ruiz, abuela», sin el «Contada por».
  final String contadaPor;

  /// «4:12» si tiene audio; sin audio la ficha dice «Texto».
  final String? duracionAudio;
  final EstadoSello? sello;
  final bool compacta;

  /// En una lista de varios sitios, la fila también dice cuál.
  final bool conSitio;
  final Widget? extra;
  final VoidCallback? onTap;

  String get _sitio => pueblo == null ? lugar : '$lugar · $pueblo';

  String get _leida => [
    titulo,
    if (sello != null) sello!.nombre,
    _sitio,
    [categoryLabel(categoria), ?epoca].join(', '),
    'Contada por $contadaPor',
    duracionAudio == null ? 'Texto' : (duracionAudio!.isEmpty ? 'Audio' : 'Audio, $duracionAudio'),
  ].join('. ');

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final texto = Theme.of(context).textTheme;
    final apoyo = texto.bodySmall!.copyWith(color: c.piedra);
    final tipo = TipoVisual.de(categoria);
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sello != null) ...[Sello(sello!), const SizedBox(height: 8)],
        Text(
          titulo,
          style: texto.titleMedium!.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: c.tinta),
        ),
        const SizedBox(height: 4),
        if (!compacta || conSitio) Text(_sitio, style: apoyo.copyWith(fontWeight: FontWeight.w700)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon(tipo.icono, size: 16, color: tipo.texto(Theme.of(context).brightness)),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text([?epoca, contadaPor].join(' · '), style: apoyo)),
          ],
        ),
      ],
    );
    final audio = duracionAudio;
    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: datos),
            const SizedBox(width: 12),
            if (audio == null)
              Text('Texto', style: apoyo)
            else
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: const Key('ficha-play'),
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(color: c.filete, shape: BoxShape.circle),
                    child: Icon(LucideIcons.play, size: 22, color: c.tinta),
                  ),
                  if (audio.isNotEmpty) ...[const SizedBox(height: 4), Text(audio, style: apoyo)],
                ],
              ),
          ],
        ),
        ?extra,
      ],
    );
    return PlacaPulsable(
      key: const Key('ficha-caja'),
      onPressed: onTap,
      hunde: false,
      etiqueta: _leida,
      color: compacta ? null : c.superficie,
      radio: compacta ? 0 : 18,
      sombra: compacta ? null : sombraPlaca(c),
      padding: compacta ? EdgeInsets.zero : const EdgeInsets.all(16),
      alineacion: Alignment.topLeft,
      child: ExcludeSemantics(
        child: compacta
            ? Container(
                key: const Key('ficha-linea'),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.filete)),
                ),
                child: contenido,
              )
            : contenido,
      ),
    );
  }
}
