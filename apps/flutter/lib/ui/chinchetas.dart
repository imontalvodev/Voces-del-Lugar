import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show Epsg3857;
import 'package:latlong2/latlong.dart' hide Path;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';

/// Un lugar del mapa con sus historias, en el orden en que llegaron.
class Lugar {
  Lugar({required this.id, required this.nombre, required this.punto, required this.historias});

  final String id;
  final String nombre;
  final LatLng punto;
  final List<StoryPin> historias;
}

/// Agrupa las historias por lugar: una chincheta por sitio, no por historia.
List<Lugar> lugaresDe(List<StoryPin> historias) {
  final porId = <String, Lugar>{};
  for (final h in historias) {
    porId
        .putIfAbsent(h.placeId, () => Lugar(id: h.placeId, nombre: h.placeName, punto: h.point, historias: []))
        .historias
        .add(h);
  }
  return porId.values.toList();
}

String recuentoHistorias(int n) => n == 1 ? '1 historia' : '$n historias';

/// Sitios que a un zoom dado quedan tan juntos que se pintan como uno.
class Grupo {
  Grupo(this.lugares);

  final List<Lugar> lugares;

  bool get solo => lugares.length == 1;

  int get historias => lugares.fold(0, (suma, l) => suma + l.historias.length);

  LatLng get punto {
    if (solo) return lugares.first.punto;
    var lat = 0.0;
    var lng = 0.0;
    for (final l in lugares) {
      lat += l.punto.latitude;
      lng += l.punto.longitude;
    }
    return LatLng(lat / lugares.length, lng / lugares.length);
  }
}

const _cercania = 46.0;
const _anchoPin = 38.0;
const _altoPin = 48.0;
const _anchoRotulo = 130.0;
const _huecoRotulo = 11.0;
const _zoomRotulos = 14.0;

const _estiloRotulo = TextStyle(
  fontFamily: 'AtkinsonHyperlegibleNext',
  fontSize: 15,
  height: 1.2,
  fontWeight: FontWeight.w700,
  letterSpacing: 0,
  wordSpacing: 0,
);

/// Primero los sitios con más historias; el id desempata para que el resultado
/// no dependa del orden en que lleguen.
int _porPeso(Lugar a, Lugar b) {
  final n = b.historias.length.compareTo(a.historias.length);
  return n != 0 ? n : a.id.compareTo(b.id);
}

/// Junta cada sitio con el primer grupo cuya cabeza esté a 46 px o menos. El
/// sitio [aparte] se queda siempre solo.
List<Grupo> agrupar(List<Lugar> lugares, double zoom, {String? aparte}) {
  final grupos = <Grupo>[];
  final cabezas = <Offset>[];
  // Rejilla de celdas del tamaño del radio: basta mirar las nueve vecinas.
  final rejilla = <(int, int), List<int>>{};
  for (final lugar in [...lugares]..sort(_porPeso)) {
    final p = const Epsg3857().latLngToOffset(lugar.punto, zoom);
    if (lugar.id == aparte) {
      grupos.add(Grupo([lugar]));
      cabezas.add(p);
      continue;
    }
    final x = (p.dx / _cercania).floor();
    final y = (p.dy / _cercania).floor();
    int? destino;
    for (var i = x - 1; i <= x + 1; i++) {
      for (var j = y - 1; j <= y + 1; j++) {
        for (final g in rejilla[(i, j)] ?? const <int>[]) {
          if ((destino == null || g < destino) && (cabezas[g] - p).distance <= _cercania) destino = g;
        }
      }
    }
    if (destino != null) {
      grupos[destino].lugares.add(lugar);
    } else {
      rejilla.putIfAbsent((x, y), () => []).add(grupos.length);
      grupos.add(Grupo([lugar]));
      cabezas.add(p);
    }
  }
  return grupos;
}

/// Los títulos que caben junto a su chincheta sin pisar nada.
Map<String, String> rotulos(List<Grupo> grupos, double zoom, TextScaler escala) {
  if (zoom < _zoomRotulos) return {};
  final ocupado = <Rect>[];
  final solos = <(Lugar, Offset)>[];
  for (final g in grupos) {
    final p = const Epsg3857().latLngToOffset(g.punto, zoom);
    if (g.solo) {
      ocupado.add(Rect.fromLTWH(p.dx - _anchoPin / 2, p.dy - _altoPin, _anchoPin, _altoPin));
      solos.add((g.lugares.first, p));
    } else {
      final lado = CirculoGrupo.lado(g.historias);
      ocupado.add(Rect.fromCenter(center: p, width: lado, height: lado));
    }
  }
  solos.sort((a, b) => _porPeso(a.$1, b.$1));
  final textos = <String, String>{};
  for (final (lugar, p) in solos) {
    final titulo = lugar.historias.first.title;
    final pintor = TextPainter(
      text: TextSpan(text: titulo, style: _estiloRotulo),
      textDirection: TextDirection.ltr,
      textScaler: escala,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: _anchoRotulo);
    final caja = Rect.fromLTWH(
      p.dx + _anchoPin / 2 + _huecoRotulo,
      p.dy - _altoPin + _anchoPin / 2 - pintor.height / 2,
      pintor.width,
      pintor.height,
    );
    pintor.dispose();
    if (ocupado.any(caja.overlaps)) continue;
    ocupado.add(caja);
    textos[lugar.id] = titulo;
  }
  return textos;
}

/// La gota que marca un sitio, con el color y el dibujo de su primera historia.
/// La punta queda en el centro del borde inferior.
class Chincheta extends StatelessWidget {
  const Chincheta({super.key, required this.lugar, this.elegida = false, this.rotulo, required this.onTap});

  final Lugar lugar;
  final bool elegida;
  final String? rotulo;
  final VoidCallback? onTap;

  /// La normal se dibuja de 38 de ancho, pero ocupa 48 para poder tocarla.
  static Size medida({bool elegida = false}) => elegida ? PinNuevo.medida : const Size(48, _altoPin);

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final tipo = TipoVisual.de(lugar.historias.first.category);
    final caja = medida(elegida: elegida);
    final ancho = elegida ? PinNuevo.medida.width : _anchoPin;
    final arriba = caja.height - (elegida ? PinNuevo.medida.height : _altoPin);
    final derecha = (caja.width + ancho) / 2;
    final n = lugar.historias.length;
    return Semantics(
      button: true,
      selected: elegida,
      label: '${lugar.nombre}: ${recuentoHistorias(n)}${elegida ? ', seleccionado' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.fromSize(
          size: caja,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: (caja.width - ancho) / 2,
                top: arriba,
                width: ancho,
                height: caja.height - arriba,
                child: _Gota(relleno: tipo.relleno, borde: Colors.white, icono: tipo.icono, dibujo: Colors.white),
              ),
              if (n > 1)
                Positioned(
                  left: derecha - 12,
                  top: arriba - 6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(color: c.tinta, borderRadius: BorderRadius.circular(10)),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        '$n',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: 'AtkinsonHyperlegibleNext',
                          fontSize: 12,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: c.superficie,
                        ),
                      ),
                    ),
                  ),
                ),
              if (rotulo != null)
                Positioned(
                  left: derecha + _huecoRotulo,
                  top: arriba + ancho / 2,
                  width: _anchoRotulo,
                  child: FractionalTranslation(
                    translation: const Offset(0, -0.5),
                    child: Text(
                      rotulo!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _estiloRotulo.copyWith(
                        color: tipo.texto(Theme.of(context).brightness),
                        shadows: [
                          for (final d in const [
                            Offset(-1.5, 0),
                            Offset(1.5, 0),
                            Offset(0, -1.5),
                            Offset(0, 1.5),
                            Offset(-1, -1),
                            Offset(1, -1),
                            Offset(-1, 1),
                            Offset(1, 1),
                          ])
                            Shadow(color: c.superficie, offset: d, blurRadius: 1),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Varios sitios juntos: el número de historias; al tocarlo se acerca el mapa.
class CirculoGrupo extends StatelessWidget {
  const CirculoGrupo({super.key, required this.grupo, required this.onTap});

  final Grupo grupo;
  final VoidCallback onTap;

  /// De 48 (hasta 9 historias) a 76 (200 o más).
  static double lado(int historias) => 48 + 28 * math.min(math.max(historias - 9, 0), 191) / 191;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final n = grupo.historias;
    final diametro = lado(n);
    return Semantics(
      button: true,
      label: '${recuentoHistorias(n)} en ${grupo.lugares.length} sitios. Acercar',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: diametro,
          height: diametro,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: c.acento,
            shape: BoxShape.circle,
            border: Border.all(color: c.superficie, width: 3),
            boxShadow: [sombraPlaca(c)],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              n > 999 ? '999+' : '$n',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: 'AtkinsonHyperlegibleNext',
                fontSize: 17,
                height: 1,
                fontWeight: FontWeight.w800,
                color: c.sobreAcento,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// El sitio nuevo al tocar un hueco del mapa.
class PinNuevo extends StatelessWidget {
  const PinNuevo({super.key});

  static const medida = Size(54, 68);

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    return Semantics(
      label: 'Sitio elegido',
      child: SizedBox.fromSize(
        size: medida,
        child: _Gota(relleno: c.acento, borde: Colors.white, icono: LucideIcons.plus, dibujo: c.sobreAcento),
      ),
    );
  }
}

/// Gota con el dibujo en la cabeza redonda; llena el hueco que le den.
class _Gota extends StatelessWidget {
  const _Gota({required this.relleno, required this.borde, required this.icono, required this.dibujo});

  final Color relleno;
  final Color borde;
  final IconData icono;
  final Color dibujo;

  @override
  Widget build(BuildContext context) {
    final sombra = VdlColors.of(context).sombraBoton;
    return CustomPaint(
      painter: _PintorGota(relleno, borde, sombra),
      child: LayoutBuilder(
        builder: (context, hueco) => Align(
          alignment: Alignment.topCenter,
          child: SizedBox.square(
            dimension: hueco.maxWidth,
            child: Icon(icono, size: hueco.maxWidth * 0.5, color: dibujo),
          ),
        ),
      ),
    );
  }
}

class _PintorGota extends CustomPainter {
  _PintorGota(this.relleno, this.borde, this.sombra);

  final Color relleno;
  final Color borde;
  final Color sombra;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w / 2;
    final hombro = h - (h - r) * 0.35;
    final gota = Path()
      ..moveTo(r, h)
      ..cubicTo(r * 0.55, hombro, 0, r * 1.6, 0, r)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..cubicTo(w, r * 1.6, r * 1.45, hombro, r, h)
      ..close();
    canvas.drawPath(
      gota.shift(const Offset(0, 2)),
      Paint()
        ..color = sombra
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(gota, Paint()..color = relleno);
    canvas.drawPath(
      gota,
      Paint()
        ..color = borde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_PintorGota old) => old.relleno != relleno || old.borde != borde || old.sombra != sombra;
}
