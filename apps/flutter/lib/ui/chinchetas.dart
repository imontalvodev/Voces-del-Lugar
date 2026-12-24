import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show Epsg3857;
import 'package:latlong2/latlong.dart' hide Path;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/cosas.dart';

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

/// A esta distancia en píxeles, o menos, dos sitios se pintan como uno.
const cercania = 56.0;
const _anchoRotulo = 132.0;
const _huecoRotulo = 1.0;
const _zoomRotulos = 14.0;

const _estiloRotulo = TextStyle(
  fontFamily: 'Gabarito',
  fontSize: 16,
  height: 1.1,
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

/// Junta cada sitio con el primer grupo cuya cabeza esté a [cercania] o menos. El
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
    final x = (p.dx / cercania).floor();
    final y = (p.dy / cercania).floor();
    int? destino;
    for (var i = x - 1; i <= x + 1; i++) {
      for (var j = y - 1; j <= y + 1; j++) {
        for (final g in rejilla[(i, j)] ?? const <int>[]) {
          if ((destino == null || g < destino) && (cabezas[g] - p).distance <= cercania) destino = g;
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

/// Los títulos que caben debajo de su cosa sin pisar nada.
Map<String, String> rotulos(List<Grupo> grupos, double zoom, TextScaler escala) {
  if (zoom < _zoomRotulos) return {};
  final ocupado = <Rect>[];
  final solos = <(Lugar, Offset)>[];
  for (final g in grupos) {
    final p = const Epsg3857().latLngToOffset(g.punto, zoom);
    if (g.solo) {
      final caja = Chincheta.medida();
      ocupado.add(Rect.fromLTWH(p.dx - caja.width / 2, p.dy - caja.height, caja.width, caja.height));
      solos.add((g.lugares.first, p));
    } else {
      ocupado.add(Rect.fromCenter(center: p, width: Monton.lado, height: Monton.lado));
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
    final caja = Rect.fromLTWH(p.dx - pintor.width / 2, p.dy + _huecoRotulo, pintor.width, pintor.height);
    pintor.dispose();
    if (ocupado.any(caja.overlaps)) continue;
    ocupado.add(caja);
    textos[lugar.id] = titulo;
  }
  return textos;
}

/// Un sitio del mapa: la cosa de su primera historia. Se apoya en el centro del
/// borde inferior.
class Chincheta extends StatelessWidget {
  const Chincheta({super.key, required this.lugar, this.elegida = false, this.rotulo, required this.onTap});

  final Lugar lugar;
  final bool elegida;
  final String? rotulo;
  final VoidCallback? onTap;

  static Size medida({bool elegida = false}) => Size.square(elegida ? 84 : 56);

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final caja = medida(elegida: elegida);
    final n = lugar.historias.length;
    final cosa = lugar.historias.first.symbol;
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
              DibujoCosa(cosa, lado: caja.width, borde: true),
              if (n > 1) Positioned(right: -8, top: -4, child: _Cuantas(n)),
              if (rotulo != null)
                Positioned(
                  left: (caja.width - _anchoRotulo) / 2,
                  top: caja.height + _huecoRotulo,
                  width: _anchoRotulo,
                  child: Text(
                    rotulo!,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: _estiloRotulo.copyWith(
                      color: c.tinta,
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
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuántas historias hay, en la esquina de la cosa.
class _Cuantas extends StatelessWidget {
  const _Cuantas(this.n);

  final int n;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(color: c.tinta, borderRadius: BorderRadius.circular(13)),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          n > 999 ? '999+' : '$n',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: 'Gabarito',
            fontSize: 15,
            height: 1,
            fontWeight: FontWeight.w700,
            color: c.superficie,
          ),
        ),
      ),
    );
  }
}

/// Varios sitios juntos: dos cosas amontonadas y el número de historias; al
/// tocarlas se acerca el mapa.
class Monton extends StatelessWidget {
  const Monton({super.key, required this.grupo, required this.onTap});

  final Grupo grupo;
  final VoidCallback onTap;

  static const lado = 68.0;

  @override
  Widget build(BuildContext context) {
    final n = grupo.historias;
    final cosas = {
      for (final l in grupo.lugares)
        for (final h in l.historias) h.symbol,
    };
    return Semantics(
      button: true,
      label: '${recuentoHistorias(n)} en ${grupo.lugares.length} sitios. Acercar',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: lado,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Transform.rotate(angle: -0.2, child: DibujoCosa(cosas.last, lado: 46, borde: true)),
              ),
              Positioned(right: 0, bottom: 0, child: DibujoCosa(cosas.first, lado: 50, borde: true)),
              Positioned(right: -8, top: -4, child: _Cuantas(n)),
            ],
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
