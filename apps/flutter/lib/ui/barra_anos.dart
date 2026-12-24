import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/placa.dart';

/// La barra de años: cuántas historias hay de cada década. Se elige una
/// tocándola, arrastrando o con las flechas del teclado.
class BarraAnos extends StatefulWidget {
  const BarraAnos({super.key, required this.cuantas, required this.elegida, required this.onElegir});

  /// Historias por época, con las claves de [epocas].
  final Map<int, int> cuantas;

  /// Sin época se ven todas; con [sinFecha] no se marca ninguna década.
  final int? elegida;
  final ValueChanged<int> onElegir;

  @override
  State<BarraAnos> createState() => _BarraAnosState();
}

class _BarraAnosState extends State<BarraAnos> {
  static const _alto = 44.0;
  static const _asa = 26.0;

  bool _foco = false;

  int get _indice => epocas.indexOf(widget.elegida ?? -1);

  void _tocar(double x, double ancho) => _ir((x / ancho * epocas.length).floor());

  void _ir(int i) {
    final epoca = epocas[i.clamp(0, epocas.length - 1)];
    if (epoca == widget.elegida) return;
    HapticFeedback.selectionClick();
    widget.onElegir(epoca);
  }

  /// La de al lado; sin ninguna elegida se empieza por la que más tiene.
  int _vecina(int paso) {
    if (_indice >= 0) return (_indice + paso).clamp(0, epocas.length - 1);
    var mayor = 0;
    for (final (i, e) in epocas.indexed) {
      if ((widget.cuantas[e] ?? 0) > (widget.cuantas[epocas[mayor]] ?? 0)) mayor = i;
    }
    return mayor;
  }

  String _leida(int i) {
    final n = widget.cuantas[epocas[i]] ?? 0;
    return '${nombreEpoca(epocas[i])}, ${n == 1 ? '1 historia' : '$n historias'}';
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent evento) {
    if (evento is KeyUpEvent) return KeyEventResult.ignored;
    final paso = switch (evento.logicalKey) {
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowLeft => -1,
      _ => 0,
    };
    if (paso == 0) return KeyEventResult.ignored;
    _ir(_vecina(paso));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final indice = _indice;
    // Las que no tienen fecha no tienen barra: no cuentan para la escala.
    final mayor = epocas.map((e) => widget.cuantas[e] ?? 0).fold(1, math.max);
    return Semantics(
      container: true,
      slider: true,
      label: 'Época',
      value: indice >= 0 ? _leida(indice) : (widget.elegida == null ? 'Todos los años' : 'Sin fecha'),
      increasedValue: _leida(_vecina(1)),
      decreasedValue: _leida(_vecina(-1)),
      onIncrease: () => _ir(_vecina(1)),
      onDecrease: () => _ir(_vecina(-1)),
      excludeSemantics: true,
      child: Focus(
        onFocusChange: (v) => setState(() => _foco = v),
        onKeyEvent: _tecla,
        child: LayoutBuilder(
          builder: (context, medidas) {
            final ancho = medidas.maxWidth;
            final paso = ancho / epocas.length;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tocar(d.localPosition.dx, ancho),
              onHorizontalDragStart: (d) => _tocar(d.localPosition.dx, ancho),
              onHorizontalDragUpdate: (d) => _tocar(d.localPosition.dx, ancho),
              child: Container(
                foregroundDecoration: _foco
                    ? BoxDecoration(
                        border: Border.all(color: c.acentoHondo, width: 3),
                        borderRadius: BorderRadius.circular(8),
                      )
                    : null,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: _alto,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (i, e) in epocas.indexed)
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                height: switch (widget.cuantas[e] ?? 0) {
                                  0 => 0,
                                  final n => 5 + (_alto - 5) * n / mayor,
                                },
                                decoration: BoxDecoration(
                                  color: widget.elegida == null || i == indice ? c.acento : c.borde,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(height: 2, color: c.tinta),
                    SizedBox(
                      height: _asa,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (indice >= 0)
                            AnimatedPositioned(
                              duration: duracion(context, duracionPulsar),
                              curve: curvaVdl,
                              left: paso * (indice + 0.5) - 20,
                              top: 0,
                              child: Container(
                                key: const Key('asa-anos'),
                                width: 40,
                                height: 24,
                                decoration: BoxDecoration(color: c.acento, borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        for (final (i, e) in epocas.indexed)
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                e == epocas.first ? '<40' : '${e % 100}'.padLeft(2, '0'),
                                style: TextStyle(
                                  fontFamily: 'Gabarito',
                                  fontSize: 15,
                                  height: 1.3,
                                  fontWeight: FontWeight.w700,
                                  color: i == indice ? c.acento : c.tinta,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
