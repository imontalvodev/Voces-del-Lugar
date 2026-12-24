import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voces/api.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/galeria.dart';

final _una = [Foto(id: 'a', url: 'http://x/a.jpg')];
final _tres = [
  Foto(id: 'a', url: 'http://x/a.jpg'),
  Foto(id: 'b', url: 'http://x/b.jpg'),
  Foto(id: 'c', url: 'http://x/c.jpg'),
];

Future<void> _montar(WidgetTester tester, List<Foto> fotos, {Future<void> Function(Foto)? onQuitar}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: vdlTheme(VdlColors.claro, Brightness.light),
      home: Scaffold(
        body: Galeria(fotos: fotos, titulo: 'La fuente', onQuitar: onQuitar),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Toca la esquina: en el centro está «Reintentar», porque en las pruebas la red siempre falla.
Future<void> _abrir(WidgetTester tester) async {
  await tester.tapAt(tester.getTopLeft(find.byKey(const ValueKey('foto-a'))) + const Offset(5, 5));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('una foto ocupa el ancho, con etiqueta', (tester) async {
    final semantica = tester.ensureSemantics();
    await _montar(tester, _una);
    expect(tester.getSize(find.byKey(const ValueKey('foto-a'))), const Size(800, 320));
    expect(find.bySemanticsLabel(RegExp('Foto 1 de 1 de «La fuente»')), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('varias fotos van en fila horizontal', (tester) async {
    await _montar(tester, _tres);
    expect(tester.widget<ListView>(find.byType(ListView)).scrollDirection, Axis.horizontal);
    expect(find.byKey(const ValueKey('foto-b')), findsOneWidget);
  });

  testWidgets('si falla la carga se ofrece reintentar', (tester) async {
    await _montar(tester, _una);
    expect(find.text('No se pudo cargar la foto'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byTooltip('Cerrar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el visor pasa de foto y atrás lo cierra', (tester) async {
    await _montar(tester, _tres);
    await _abrir(tester);
    expect(find.text('1 de 3'), findsOneWidget);
    expect(find.text('Quitar foto'), findsNothing);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('2 de 3'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cerrar'), findsNothing);
  });

  testWidgets('quitar pide confirmación, llama a onQuitar y cierra', (tester) async {
    final quitadas = <String>[];
    await _montar(tester, _una, onQuitar: (f) async => quitadas.add(f.id));
    await _abrir(tester);
    await tester.tap(find.text('Quitar foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(quitadas, isEmpty);
    await tester.tap(find.text('Quitar foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, quitar la foto'));
    await tester.pumpAndSettle();
    expect(quitadas, ['a']);
    expect(find.byTooltip('Cerrar'), findsNothing);
  });
}
