import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

/// La cosa que recuerda una historia: así se la ve en el mapa y en las listas.
/// Las claves son las que acepta la API en `symbol`.
class Cosa {
  const Cosa._(this.clave, this.nombre, this._trazos);

  final String clave;
  final String nombre;
  final List<_Trazo> _trazos;

  /// Una clave que esta versión no conoce se ve como un libro.
  static Cosa de(String clave) => _porClave[clave] ?? _porClave['libro']!;

  static final _porClave = {for (final c in todas) c.clave: c};

  static const todas = [
    Cosa._('pan', 'Pan', [
      _Trazo('M10 40C4 30 14 16 32 14s28 12 24 24c-3 10-14 14-26 14-9 0-16-4-20-12z', Color(0xFFD98A3D)),
      _Trazo('M20 24l7 12M30 20l7 12M41 19l6 11', Color(0xFFFFE2B8), 4.5),
    ]),
    Cosa._('taza', 'Taza', [
      _Trazo('M45 31h4a7 7 0 0 1 0 15h-5', Color(0xFF2F7FD0), 5),
      _Trazo('M11 26h36v14c0 9-6 15-14 15h-8c-8 0-14-6-14-15z', Color(0xFF2F7FD0)),
      _Trazo('M11 31h36v6H11z', Color(0xFFCFE4FA)),
      _Trazo('M8 56h42v4H8z', Color(0xFF1D5A9C)),
      _Trazo('M22 19c-3-4 3-6 0-11M35 19c-3-4 3-6 0-11', Color(0xFF8FA3BF), 3.5),
    ]),
    Cosa._('cantaro', 'Cántaro', [
      _Trazo(
        'M25 6h14v5l-3 4v5c9 4 14 11 14 20 0 11-8 18-18 18s-18-7-18-18c0-9 5-16 14-20v-5l-3-4z',
        Color(0xFFC65D34),
      ),
      _Trazo('M39 11c10-2 14 7 8 14', Color(0xFFC65D34), 4.5),
      _Trazo('M15 36c11 5 23 5 34 0M15 43c11 5 23 5 34 0', Color(0xFFFFD9BF), 3),
    ]),
    Cosa._('pez', 'Pez', [
      _Trazo('M44 32L59 18c2 9 2 19 0 28z', Color(0xFF1C8C9E)),
      _Trazo('M5 32c7-12 17-17 27-15 9 2 14 9 18 15-4 6-9 13-18 15-10 2-20-3-27-15z', Color(0xFF28B3C6)),
      _Trazo('M25 21c4 7 4 15 0 22M34 25c3 5 3 9 0 14', Color(0xFFBDEEF4), 3),
      _Trazo('M13 29a3 3 0 1 0 6 0a3 3 0 1 0 -6 0z', Color(0xFF1E2B52)),
    ]),
    Cosa._('bombilla', 'Bombilla', [
      _Trazo('M32 6a19 19 0 0 0-11 34.5c2.5 2 3 4 3 6.5h16c0-2.5.5-4.5 3-6.5A19 19 0 0 0 32 6z', Color(0xFFFFD23F)),
      _Trazo('M24 47h16v5H24zM26 52h12v5a3 3 0 0 1-3 3h-6a3 3 0 0 1-3-3z', Color(0xFF6D7690)),
      _Trazo('M27 46V33l-4-5M37 46V33l4-5M27 33h10', Color(0xFFC77E00), 2.5),
    ]),
    Cosa._('vela', 'Vela', [
      _Trazo('M32 3c6 8 8 12 8 16a8 8 0 0 1-16 0c0-4 2-8 8-16z', Color(0xFFFF9F1C)),
      _Trazo('M32 12c3 4 4 6 4 8a4 4 0 0 1-8 0c0-2 1-4 4-8z', Color(0xFFFFE08A)),
      _Trazo('M32 25v6', Color(0xFF1E2B52), 3),
      _Trazo('M23 30h18v23H23z', Color(0xFFF2E3C6)),
      _Trazo('M28 31v9M36 31v5', Color(0xFFD9C196), 3.5),
      _Trazo('M12 52h40v4c0 3-2 5-5 5H17c-3 0-5-2-5-5z', Color(0xFFB8763A)),
    ]),
    Cosa._('farolillo', 'Farolillo', [
      _Trazo('M32 3v8', Color(0xFF1E2B52), 3),
      _Trazo('M22 11h20v5H22zM24 47h16v5H24z', Color(0xFF1E2B52)),
      _Trazo('M22 16h20c9 6 9 25 0 31H22c-9-6-9-25 0-31z', Color(0xFFE5383B)),
      _Trazo('M32 16v31M24.5 16c-5 9-5 22 0 31M39.5 16c5 9 5 22 0 31', Color(0xFFFFB3A7), 2.5),
      _Trazo('M28 52v8M32 52v10M36 52v8', Color(0xFFE5383B), 2.5),
    ]),
    Cosa._('luna', 'Luna', [
      _Trazo('M42 50A25 25 0 1 1 34 6a20 20 0 0 0 20 32 25 25 0 0 1-12 12z', Color(0xFF6C5CE0)),
      _Trazo('M50 9l1.8 4.2L56 15l-4.2 1.8L50 21l-1.8-4.2L44 15l4.2-1.8z', Color(0xFFFFD23F)),
    ]),
    Cosa._('campana', 'Campana', [
      _Trazo('M32 6c-11 0-16 9-16 20 0 12-3 16-7 21h46c-4-5-7-9-7-21 0-11-5-20-16-20z', Color(0xFFE8A21A)),
      _Trazo('M9 47h46v6H9z', Color(0xFFB87400)),
      _Trazo('M27 57a5 5 0 1 0 10 0a5 5 0 1 0 -10 0z', Color(0xFF7A4B00)),
      _Trazo('M24 15c-3 4-3 9-3 14', Color(0xFFFFDD8A), 3.5),
    ]),
    Cosa._('reloj', 'Reloj', [
      _Trazo('M18 54l-5 6M46 54l5 6', Color(0xFF8C3B2E), 5),
      _Trazo('M8 17a10 10 0 0 1 16-9zM56 17A10 10 0 0 0 40 8z', Color(0xFF8C3B2E)),
      _Trazo('M8 34a24 24 0 1 0 48 0a24 24 0 1 0 -48 0z', Color(0xFFD9513C)),
      _Trazo('M15 34a17 17 0 1 0 34 0a17 17 0 1 0 -34 0z', Color(0xFFFFF6E8)),
      _Trazo('M32 24v10l7 5', Color(0xFF1E2B52), 4),
    ]),
    Cosa._('radio', 'Radio', [
      _Trazo('M18 20L46 6', Color(0xFF1E2B52), 3.5),
      _Trazo('M10 18h44c3 0 5 2 5 5v28c0 3-2 5-5 5H10c-3 0-5-2-5-5V23c0-3 2-5 5-5z', Color(0xFFA5552B)),
      _Trazo('M11 37a11 11 0 1 0 22 0a11 11 0 1 0 -22 0z', Color(0xFFF6D9A8)),
      _Trazo('M17.5 37a4.5 4.5 0 1 0 9 0a4.5 4.5 0 1 0 -9 0z', Color(0xFF6B3216)),
      _Trazo('M38 26h15v8H38z', Color(0xFFF6D9A8)),
      _Trazo('M38 45a4 4 0 1 0 8 0a4 4 0 1 0 -8 0z', Color(0xFFF6D9A8)),
      _Trazo('M47 45a4 4 0 1 0 8 0a4 4 0 1 0 -8 0z', Color(0xFFF6D9A8)),
    ]),
    Cosa._('guitarra', 'Guitarra', [
      _Trazo('M36 28L54 10', Color(0xFF1E2B52), 6),
      _Trazo('M51 5l8 8', Color(0xFF1E2B52), 6),
      _Trazo('M40 24c5 5 4 10 0 13s-2 7-4 12c-4 10-17 13-25 5S6 33 16 29c5-2 8-1 11-5s8-5 13 0z', Color(0xFFE0872B)),
      _Trazo('M23.5 36a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0 -11 0z', Color(0xFF5B2D0E)),
      _Trazo('M14 44l7 7', Color(0xFF5B2D0E), 4),
    ]),
    Cosa._('balon', 'Balón', [
      _Trazo('M7 33a25 25 0 1 0 50 0a25 25 0 1 0 -50 0z', Color(0xFFF4F6FB)),
      _Trazo('M7 33a25 25 0 1 0 50 0a25 25 0 1 0 -50 0z', Color(0xFF1E2B52), 3),
      _Trazo('M32 23l9.5 7-3.6 11H26l-3.5-11z', Color(0xFF1E2B52)),
      _Trazo('M32 23V9M41.5 30l13-5M38 41l8 12M26 41l-8 12M22.5 30l-13-5', Color(0xFF1E2B52), 3),
    ]),
    Cosa._('bici', 'Bici', [
      _Trazo('M4 43a11 11 0 1 0 22 0a11 11 0 1 0 -22 0z', Color(0xFF1E2B52), 4),
      _Trazo('M38 43a11 11 0 1 0 22 0a11 11 0 1 0 -22 0z', Color(0xFF1E2B52), 4),
      _Trazo('M15 43l9-20h18l7 20M24 23l9 20h-18M33 43l9-20', Color(0xFFE5383B), 4.5),
      _Trazo('M19 18h10M42 23l-2-8h8', Color(0xFF1E2B52), 4.5),
    ]),
    Cosa._('tren', 'Tren', [
      _Trazo('M18 5h28c6 0 9 4 9 9v28c0 5-4 9-9 9H18c-5 0-9-4-9-9V14c0-5 3-9 9-9z', Color(0xFF2A9D6F)),
      _Trazo('M16 15h32v14H16z', Color(0xFFD8F2FA)),
      _Trazo('M32 15v14', Color(0xFF2A9D6F), 4),
      _Trazo('M9 34h46v4H9z', Color(0xFFFFD23F)),
      _Trazo('M15.5 44a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0z', Color(0xFFFFF6E8)),
      _Trazo('M41.5 44a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0z', Color(0xFFFFF6E8)),
      _Trazo('M20 53l-6 7M44 53l6 7', Color(0xFF1E2B52), 4.5),
    ]),
    Cosa._('barco', 'Barco', [
      _Trazo('M31 6v36', Color(0xFF1E2B52), 3.5),
      _Trazo('M34 8c12 8 17 17 18 28H34z', Color(0xFFE5383B)),
      _Trazo('M28 14c-7 6-11 13-13 22h13z', Color(0xFFF6B8A8)),
      _Trazo('M6 42h52c-2 10-8 16-15 16H20C13 58 8 52 6 42z', Color(0xFF2450A8)),
      _Trazo('M14 49h36', Color(0xFFBFD4FF), 3),
    ]),
    Cosa._('llave', 'Llave', [
      _Trazo('M9 20a11 11 0 1 0 22 0a11 11 0 1 0 -22 0z', Color(0xFF5C7089), 7),
      _Trazo('M28 28l27 27M46 46l7-7M38 38l6-6', Color(0xFF5C7089), 7),
    ]),
    Cosa._('tijeras', 'Tijeras', [
      _Trazo('M20 42L46 7c4 4 3 9 0 13L27 46zM44 42L18 7c-4 4-3 9 0 13l19 26z', Color(0xFF9AA6BD)),
      _Trazo('M8.5 50a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z', Color(0xFF2A9D6F), 6),
      _Trazo('M38.5 50a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z', Color(0xFF2A9D6F), 6),
      _Trazo('M29.5 30a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0z', Color(0xFF1E2B52)),
    ]),
    Cosa._('sombrero', 'Sombrero', [
      _Trazo('M3 44c0-5 10-8 29-8s29 3 29 8-10 9-29 9S3 49 3 44z', Color(0xFFC99A4B)),
      _Trazo('M16 42c0-16 4-27 9-27 3 0 4 3 7 3s4-3 7-3c5 0 9 11 9 27-9 4-23 4-32 0z', Color(0xFFE2B765)),
      _Trazo('M16 35c10 4 22 4 32 0v7c-9 4-23 4-32 0z', Color(0xFF8C3B2E)),
    ]),
    Cosa._('carta', 'Carta', [
      _Trazo('M8 13h48c2 0 4 2 4 4v31c0 2-2 4-4 4H8c-2 0-4-2-4-4V17c0-2 2-4 4-4z', Color(0xFFF3DDB3)),
      _Trazo('M7 17l25 19 25-19', Color(0xFFB98A45), 3.5),
      _Trazo('M7 48l15-15M57 48L42 33', Color(0xFFD9BC85), 3),
      _Trazo('M25 37a7 7 0 1 0 14 0a7 7 0 1 0 -14 0z', Color(0xFFD9363E)),
    ]),
    Cosa._('libro', 'Libro', [
      _Trazo('M32 16c-7-6-16-7-27-6v40c11-1 20 0 27 6 7-6 16-7 27-6V10c-11-1-20 0-27 6z', Color(0xFF7A3FA0)),
      _Trazo('M31 18c-6-4-13-5-21-5v32c8 0 15 1 21 5zM33 18c6-4 13-5 21-5v32c-8 0-15 1-21 5z', Color(0xFFFFF6E8)),
      _Trazo('M16 22c4 0 7 1 10 2M16 30c4 0 7 1 10 2M48 22c-4 0-7 1-10 2M48 30c-4 0-7 1-10 2', Color(0xFFB79AC9), 3),
    ]),
    Cosa._('camara', 'Cámara', [
      _Trazo('M22 16l4-7h12l4 7z', Color(0xFF3B4A73)),
      _Trazo('M9 16h46c3 0 5 2 5 5v28c0 3-2 5-5 5H9c-3 0-5-2-5-5V21c0-3 2-5 5-5z', Color(0xFF3B4A73)),
      _Trazo('M4 25h56v6H4z', Color(0xFF8FA3BF)),
      _Trazo('M18 35a14 14 0 1 0 28 0a14 14 0 1 0 -28 0z', Color(0xFFF4F6FB)),
      _Trazo('M23 35a9 9 0 1 0 18 0a9 9 0 1 0 -18 0z', Color(0xFF1E2B52)),
      _Trazo('M26.2 32a2.8 2.8 0 1 0 5.6 0a2.8 2.8 0 1 0 -5.6 0z', Color(0xFF9CC4FF)),
      _Trazo('M49.5 21a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0z', Color(0xFFFFD23F)),
    ]),
    Cosa._('arbol', 'Árbol', [
      _Trazo('M28 38h8l3 22H25z', Color(0xFF8A5A33)),
      _Trazo(
        'M32 4c8 0 13 5 14 11 7 2 11 7 11 13 0 8-6 14-14 14H21C13 42 7 36 7 28c0-6 4-11 11-13 1-6 6-11 14-11z',
        Color(0xFF3E9B4F),
      ),
      _Trazo('M20 26c1-4 4-6 8-6M38 32c4 0 7-2 8-6', Color(0xFFA9DDA6), 3.5),
    ]),
    Cosa._('flor', 'Flor', [
      _Trazo('M32 34v26', Color(0xFF3E9B4F), 4.5),
      _Trazo('M32 56c-2-9-9-12-17-12 1 8 8 13 17 12zM32 52c2-8 8-11 16-11-1 8-7 12-16 11z', Color(0xFF3E9B4F)),
      _Trazo('M24 11a8 8 0 1 0 16 0a8 8 0 1 0 -16 0z', Color(0xFFF0649A)),
      _Trazo('M35 19a8 8 0 1 0 16 0a8 8 0 1 0 -16 0z', Color(0xFFF0649A)),
      _Trazo('M31 31a8 8 0 1 0 16 0a8 8 0 1 0 -16 0z', Color(0xFFF0649A)),
      _Trazo('M17 31a8 8 0 1 0 16 0a8 8 0 1 0 -16 0z', Color(0xFFF0649A)),
      _Trazo('M13 19a8 8 0 1 0 16 0a8 8 0 1 0 -16 0z', Color(0xFFF0649A)),
      _Trazo('M25 22a7 7 0 1 0 14 0a7 7 0 1 0 -14 0z', Color(0xFFFFD23F)),
    ]),
  ];
}

/// Un trazo sobre un lienzo de 64 × 64: relleno o, con [ancho], solo línea.
class _Trazo {
  const _Trazo(this.d, this.color, [this.ancho]);

  final String d;
  final Color color;
  final double? ancho;
}

/// El dibujo de una cosa, como una pegatina si lleva [borde].
class DibujoCosa extends StatelessWidget {
  const DibujoCosa(this.clave, {super.key, this.lado = 44, this.borde, this.apagada = false});

  final String clave;
  final double lado;

  /// El borde blanco que la separa del fondo. Sin decirlo, solo en oscuro.
  final bool? borde;

  /// En gris: está, pero no es de la época elegida.
  final bool apagada;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(lado),
    painter: _PintorCosa(
      Cosa.de(clave),
      borde: borde ?? Theme.of(context).brightness == Brightness.dark,
      apagada: apagada,
    ),
  );
}

class _PintorCosa extends CustomPainter {
  _PintorCosa(this.cosa, {required this.borde, required this.apagada});

  final Cosa cosa;
  final bool borde;
  final bool apagada;

  /// Lo que sobresale el borde por cada lado, en unidades del dibujo.
  static const _grosor = 4.0;

  static final _caminos = <String, Path>{};

  static Path _camino(String d) => _caminos.putIfAbsent(d, () {
    final camino = _Camino();
    writeSvgPathDataToPath(d, camino);
    return camino.path;
  });

  static Color _gris(Color c) {
    final l = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    return Color.from(alpha: 1, red: l, green: l, blue: l);
  }

  Paint _pincel(Color color, double? ancho) {
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (ancho != null) {
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = ancho;
    }
    return p;
  }

  void _silueta(Canvas canvas, Paint Function(double ancho) pincel) {
    for (final t in cosa._trazos) {
      final camino = _camino(t.d);
      canvas.drawPath(camino, pincel((t.ancho ?? 0) + _grosor * 2));
      if (t.ancho == null) canvas.drawPath(camino, pincel(0)..style = PaintingStyle.fill);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final margen = borde ? _grosor + 2 : 0.0;
    canvas.save();
    canvas.scale(size.width / (64 + margen * 2));
    canvas.translate(margen, margen);
    if (borde) {
      if (!apagada) {
        canvas.save();
        canvas.translate(0, 2.2);
        _silueta(canvas, (ancho) => _pincel(const Color(0xFF9AA0B0), ancho));
        canvas.restore();
      }
      _silueta(canvas, (ancho) => _pincel(Colors.white, ancho));
    }
    for (final t in cosa._trazos) {
      canvas.drawPath(_camino(t.d), _pincel(apagada ? _gris(t.color) : t.color, t.ancho));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorCosa old) => old.cosa != cosa || old.borde != borde || old.apagada != apagada;
}

class _Camino extends PathProxy {
  final path = Path();

  @override
  void close() => path.close();

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
