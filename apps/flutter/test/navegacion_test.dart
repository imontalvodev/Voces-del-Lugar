import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voces/navegacion.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';

/// Monta el armazón y devuelve cómo cambiar de sección.
Future<ValueChanged<Seccion>> _armazon(
  WidgetTester tester, {
  Size ventana = const Size(412, 915),
  bool moderador = false,
  Map<Seccion, Widget>? paginas,
}) async {
  tester.view.physicalSize = ventana;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final seccion = ValueNotifier(Seccion.mapa);
  addTearDown(seccion.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: vdlTheme(VdlColors.claro, Brightness.light),
      home: ValueListenableBuilder(
        valueListenable: seccion,
        builder: (context, actual, _) => Armazon(
          seccion: actual,
          moderador: moderador,
          paginas: paginas ?? {for (final s in Seccion.values) s: Center(child: Text('Página ${s.name}'))},
        ),
      ),
    ),
  );
  return (s) => seccion.value = s;
}

void main() {
  group('rutas', () {
    test('cada dirección lleva a su sección', () {
      expect(seccionDeRuta('/'), Seccion.mapa);
      expect(seccionDeRuta(null), Seccion.mapa);
      expect(seccionDeRuta('/mapa'), Seccion.mapa);
      expect(seccionDeRuta('/mapa?lugar=abc'), Seccion.mapa);
      expect(seccionDeRuta('/historia/abc'), Seccion.mapa);
      expect(seccionDeRuta('/contar/sitio'), Seccion.contar);
      expect(seccionDeRuta('/contar/permiso'), Seccion.contar);
      expect(seccionDeRuta('/cuenta'), Seccion.cuenta);
      expect(seccionDeRuta('/entrar'), Seccion.cuenta);
      expect(seccionDeRuta('/crear-cuenta'), Seccion.cuenta);
      expect(seccionDeRuta('/revisar'), Seccion.revisar);
      expect(seccionDeRuta('/revisar/abc'), Seccion.revisar);
      expect(seccionDeRuta('/otra-cosa'), Seccion.mapa);
    });
  });

  for (final ventana in const [Size(412, 915), Size(800, 1000), Size(1440, 1000)]) {
    testWidgets('a ${ventana.width.toInt()} de ancho no hay barras: la sección ocupa todo', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 40);
      await _armazon(
        tester,
        ventana: ventana,
        moderador: true,
        paginas: {Seccion.mapa: const SizedBox.expand(key: Key('mapa'))},
      );
      expect(tester.getRect(find.byKey(const Key('mapa'))), Offset.zero & ventana);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      for (final s in Seccion.values) {
        expect(find.text(s.nombre), findsNothing);
      }
    });
  }

  testWidgets('quien modera llega a «Por revisar»', (tester) async {
    final ir = await _armazon(tester, moderador: true);
    ir(Seccion.revisar);
    await tester.pump();
    expect(find.text('Página revisar'), findsOneWidget);
  });

  testWidgets('sin moderar no se monta «Por revisar»', (tester) async {
    await _armazon(tester);
    expect(find.text('Página revisar', skipOffstage: false), findsNothing);
  });

  testWidgets('cada sección conserva su estado al volver a ella', (tester) async {
    final pila = GlobalKey<NavigatorState>();
    final ir = await _armazon(
      tester,
      paginas: {
        Seccion.mapa: PilaSeccion(navigatorKey: pila, raiz: const Text('Raíz del mapa')),
        Seccion.cuenta: const Text('Página cuenta'),
      },
    );
    pila.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('Ficha abierta')));
    await tester.pumpAndSettle();
    ir(Seccion.cuenta);
    await tester.pumpAndSettle();
    expect(find.text('Página cuenta'), findsOneWidget);
    expect(find.text('Ficha abierta'), findsNothing);
    ir(Seccion.mapa);
    await tester.pumpAndSettle();
    expect(find.text('Ficha abierta'), findsOneWidget);
  });
}
