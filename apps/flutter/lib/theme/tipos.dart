import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// El color y el dibujo de cada tipo de historia: los mismos en la chincheta,
/// el filtro y la lista. El color nunca va solo, siempre con su dibujo.
class TipoVisual {
  const TipoVisual(this.icono, this.relleno, this._textoOscuro);

  final IconData icono;

  /// Fondo de la chincheta, con el dibujo en blanco encima.
  final Color relleno;
  final Color _textoOscuro;

  /// El color cuando se escribe o dibuja sobre el fondo del tema.
  Color texto(Brightness brillo) => brillo == Brightness.dark ? _textoOscuro : relleno;

  static TipoVisual de(String categoria) => switch (categoria) {
    'anecdota' => const TipoVisual(LucideIcons.messageSquare, Color(0xFFB3204D), Color(0xFFFF8FB0)),
    'leyenda' => const TipoVisual(LucideIcons.moon, Color(0xFF5B3FA8), Color(0xFFBFA9FF)),
    'oficio' => const TipoVisual(LucideIcons.wrench, Color(0xFF0B6B7A), Color(0xFF6FD0DF)),
    'tradicion' => const TipoVisual(LucideIcons.flame, Color(0xFFA34700), Color(0xFFFFB37A)),
    'evento' => const TipoVisual(LucideIcons.star, Color(0xFF1D5FA8), Color(0xFF8CC0FF)),
    _ => const TipoVisual(LucideIcons.bookmark, Color(0xFF51606E), Color(0xFFB7C1CB)),
  };
}
