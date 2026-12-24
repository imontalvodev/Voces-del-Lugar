import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/ui/sello.dart';

import 'ayuda.dart';

void main() {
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
