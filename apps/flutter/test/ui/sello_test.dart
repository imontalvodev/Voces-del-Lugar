import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/ui/sello.dart';

import 'ayuda.dart';

void main() {
  group('chip de tipo', () {
    testWidgets('sin elegir lleva el icono del tipo en su color y borde suave', (tester) async {
      await montar(tester, ChipTipo(categoria: 'leyenda', elegido: false, onPressed: () {}));
      expect(find.text('Leyenda'), findsOneWidget);
      final icono = tester.widget<Icon>(find.byIcon(LucideIcons.moon));
      expect(icono.color, TipoVisual.de('leyenda').texto(Brightness.light));
      final d = decoracion(tester, find.byType(ChipTipo));
      expect(d.color, claro.superficie);
      expect((d.border as Border).top, BorderSide(color: claro.borde, width: 1.5));
      expect(d.borderRadius, BorderRadius.circular(24));
      expect(tester.getSize(find.byType(ChipTipo)).height, 48);
    });

    testWidgets('el elegido va relleno de tinta con una marca y se anuncia elegido', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester, ChipTipo(categoria: 'anecdota', elegido: true, onPressed: () {}));
      expect(find.byIcon(LucideIcons.check), findsOneWidget);
      expect(find.byIcon(LucideIcons.messageSquare), findsNothing);
      expect(decoracion(tester, find.byType(ChipTipo)).color, claro.tinta);
      expect(tester.widget<Text>(find.text('Anécdota')).style!.color, claro.superficie);
      expect(tester.getSemantics(find.text('Anécdota')), isSemantics(isSelected: true, isButton: true));
      semantica.dispose();
    });

    testWidgets('«Todas» no lleva icono de tipo', (tester) async {
      var pulsado = false;
      await montar(tester, ChipTipo(categoria: null, elegido: false, onPressed: () => pulsado = true));
      expect(find.text('Todas'), findsOneWidget);
      await tester.tap(find.text('Todas'));
      expect(pulsado, isTrue);
    });

    test('cada tipo tiene su icono del diseño', () {
      expect(iconoTipo('anecdota'), LucideIcons.messageSquare);
      expect(iconoTipo('leyenda'), LucideIcons.moon);
      expect(iconoTipo('oficio'), LucideIcons.wrench);
      expect(iconoTipo('tradicion'), LucideIcons.flame);
      expect(iconoTipo('evento'), LucideIcons.star);
      expect(iconoTipo('otro'), LucideIcons.bookmark);
    });

    testWidgets('la etiqueta de tipo va con la letra normal y su icono', (tester) async {
      await montar(tester, const EtiquetaTipo('oficio'));
      expect(find.byIcon(LucideIcons.wrench), findsOneWidget);
      expect(tester.widget<Text>(find.text('Oficio')).style!.fontFamily, 'AtkinsonHyperlegibleNext');
    });
  });

  group('sello', () {
    testWidgets('cada estado lleva icono, palabra y su color', (tester) async {
      await montar(tester, Wrap(spacing: 16, runSpacing: 16, children: [for (final e in EstadoSello.values) Sello(e)]));
      for (final (estado, texto, icono, color) in [
        (EstadoSello.enRevision, 'En revisión', LucideIcons.hourglass, claro.ocreTinta),
        (EstadoSello.publicada, 'Publicada', LucideIcons.circleCheck, claro.verde),
        (EstadoSello.rechazada, 'Rechazada', LucideIcons.x, claro.peligro),
        (EstadoSello.retirada, 'Retirada', LucideIcons.eyeOff, claro.piedra),
        (EstadoSello.permisoFamilia, 'Permiso de la familia', LucideIcons.check, claro.verde),
        (EstadoSello.pendienteSubir, 'Pendiente de subir', LucideIcons.cloudUpload, claro.acento),
      ]) {
        final sello = find.byWidgetPredicate((w) => w is Sello && w.estado == estado);
        expect(
          find.descendant(of: sello, matching: find.text(texto)),
          findsOneWidget,
          reason: '$estado',
        );
        final icon = tester.widget<Icon>(find.descendant(of: sello, matching: find.byType(Icon)));
        expect(icon.icon, icono, reason: '$estado');
        expect(icon.color, color, reason: '$estado');
      }
    });

    testWidgets('en revisión y retirada llevan el borde discontinuo', (tester) async {
      await montar(tester, const Column(children: [Sello(EstadoSello.enRevision), Sello(EstadoSello.publicada)]));
      final bordes = tester.widgetList<CustomPaint>(find.byKey(const Key('sello-borde'))).toList();
      expect((bordes[0].foregroundPainter as BordeSello).discontinuo, isTrue);
      expect(bordes[1].foregroundPainter, isNull);
    });

    testWidgets('es una píldora de fondo teñido, sin girar', (tester) async {
      await montar(tester, const Sello(EstadoSello.publicada));
      expect(find.descendant(of: find.byType(Sello), matching: find.byType(Transform)), findsNothing);
      final d = tester.widget<Container>(find.byKey(const Key('sello-fondo'))).decoration as BoxDecoration;
      expect(d.borderRadius, BorderRadius.circular(14));
      expect(d.color, Color.alphaBlend(claro.verde.withValues(alpha: 0.12), claro.superficie));
    });

    testWidgets('el lector de pantalla lo oye en minúsculas', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester, const Sello(EstadoSello.enRevision));
      expect(find.bySemanticsLabel('Estado: En revisión'), findsOneWidget);
      semantica.dispose();
    });

    test('el estado de la API se traduce a su sello', () {
      expect(EstadoSello.deStatus('published'), EstadoSello.publicada);
      expect(EstadoSello.deStatus('pending_review'), EstadoSello.enRevision);
      expect(EstadoSello.deStatus('rejected'), EstadoSello.rechazada);
      expect(EstadoSello.deStatus('draft'), isNull);
    });
  });
}
