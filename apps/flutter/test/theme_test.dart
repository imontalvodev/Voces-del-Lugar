import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';

double _contraste(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  for (final (nombre, c, b) in [
    ('claro', VdlColors.claro, Brightness.light),
    ('oscuro', VdlColors.oscuro, Brightness.dark),
  ]) {
    test('en $nombre todo el texto se lee (AA, 4,5:1)', () {
      final parejas = {
        for (final fondo in [c.fondo, c.superficie, c.ficha])
          for (final (n, tinta) in [
            ('tinta', c.tinta),
            ('piedra', c.piedra),
            ('acento', c.acento),
            ('peligro', c.peligro),
          ])
            '$n sobre $fondo': (tinta, fondo),
        'sobreAcento': (c.sobreAcento, c.acento),
        'sobreOcre': (c.sobreOcre, c.ocre),
        'sobrePeligro': (c.sobrePeligro, c.peligro),
        'ocreTinta': (c.ocreTinta, c.superficie),
        'verde': (c.verde, c.superficie),
        'botón secundario': (c.tinta, c.filete),
        'acento en velo': (c.acentoHondo, c.acentoVelo),
        for (final tipo in storyCategories) ...{
          'chincheta $tipo': (Colors.white, TipoVisual.de(tipo).relleno),
          'texto $tipo': (TipoVisual.de(tipo).texto(b), c.superficie),
        },
      };
      for (final MapEntry(:key, :value) in parejas.entries) {
        expect(_contraste(value.$1, value.$2), greaterThanOrEqualTo(4.5), reason: key);
      }
    });

    test('en $nombre los bordes de los campos se distinguen (3:1)', () {
      expect(_contraste(c.borde, c.superficie), greaterThanOrEqualTo(3));
    });
  }

  test('cada tipo de historia tiene su propio dibujo', () {
    expect(storyCategories.map((t) => TipoVisual.de(t).icono).toSet(), hasLength(storyCategories.length));
  });

  for (final (nombre, c, b) in [
    ('claro', VdlColors.claro, Brightness.light),
    ('oscuro', VdlColors.oscuro, Brightness.dark),
  ]) {
    test('el ColorScheme $nombre sale de los tokens', () {
      final theme = vdlTheme(c, b);
      final scheme = theme.colorScheme;
      expect(scheme.brightness, b);
      expect(scheme.primary, c.acento);
      expect(scheme.onPrimary, c.sobreAcento);
      expect(scheme.secondary, c.ocre);
      expect(scheme.error, c.peligro);
      expect(scheme.onError, c.sobrePeligro);
      expect(scheme.surface, c.superficie);
      expect(scheme.onSurface, c.tinta);
      expect(scheme.surfaceContainerHighest, c.ficha);
      expect(scheme.outline, c.borde);
      expect(scheme.outlineVariant, c.filete);
      expect(theme.scaffoldBackgroundColor, c.fondo);
      expect(theme.extension<VdlColors>(), c);
      expect(theme.splashFactory, NoSplash.splashFactory);
    });

    test('la letra $nombre es Atkinson con la escala del diseño', () {
      final text = vdlTheme(c, b).textTheme;
      expect(text.bodyMedium!.fontFamily, 'AtkinsonHyperlegibleNext');
      expect(text.displaySmall!.fontSize, 44);
      expect(text.headlineMedium!.fontSize, 34);
      expect(text.titleLarge!.fontSize, 23);
      expect(text.titleMedium!.fontSize, 21);
      expect(text.bodyLarge!.fontSize, 19);
      expect(text.bodyMedium!.fontSize, 18);
      expect(text.bodySmall!.fontSize, 16);
      expect(text.labelLarge!.fontWeight, FontWeight.w800);
      expect(text.bodyMedium!.color, c.tinta);
    });
  }

  testWidgets('las piezas leen los colores del tema con VdlColors.of', (tester) async {
    late VdlColors leidos;
    await tester.pumpWidget(
      Theme(
        data: vdlTheme(VdlColors.oscuro, Brightness.dark),
        child: Builder(
          builder: (context) {
            leidos = VdlColors.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(leidos, VdlColors.oscuro);
  });

  test('la sombra de lo que flota es suave y cae hacia abajo', () {
    final sombra = sombraPlaca(VdlColors.claro, 3);
    expect(sombra.blurRadius, greaterThan(0));
    expect(sombra.offset, const Offset(0, 3));
    expect(sombra.color, VdlColors.claro.sombraBoton);
  });
}
