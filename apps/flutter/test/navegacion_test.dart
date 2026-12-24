import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/navegacion.dart';
import 'package:voces/shell.dart';
import 'package:voces/theme/letra.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/ficha.dart';

Map<String, dynamic> _historia(int i, String lugar, double lat) => {
  'id': 's$i',
  'number': i,
  'title': 'Historia $i',
  'narrator_name': 'Carmen Ruiz',
  'narrator_relation': 'abuela',
  'decade_approx': 1950,
  'license': 'CC-BY-SA-4.0',
  'status': 'published',
  'category': 'anecdota',
  'place': {'id': lugar, 'name': lugar, 'latitude': lat, 'longitude': -3.7},
  'media': <dynamic>[],
};

/// Monta la app entera, con dos sitios en el mapa y la cola de revisión vacía.
Future<VocesApi> _app(WidgetTester tester, {required Seccion inicial, String? rol}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = VocesApi(
    client: MockClient((request) async {
      final mapa = request.url.path.endsWith('/stories/map');
      return http.Response(jsonEncode(mapa ? [_historia(1, 'plaza', 40.2), _historia(2, 'ancha', 42.2)] : []), 200);
    }),
  );
  if (rol != null) {
    api.account = Account(token: 't', id: 'u1', displayName: 'Lucía', role: rol, email: 'lucia@correo.es');
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: vdlTheme(VdlColors.claro, Brightness.light),
      builder: (context, child) => EscalaLetra(preferencia: PreferenciaLetra(TamanoLetra.normal), child: child!),
      home: AppShell(api: api, inicial: inicial, conTeselas: false),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Seccion _seccionDeLaShell(WidgetTester tester) => tester.widget<Armazon>(find.byType(Armazon)).seccion;

/// Deja pasar la espera del doble toque y la recarga del mapa.
Future<void> _asentar(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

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

  testWidgets('entrando por «Cuenta», Atrás en el mapa cierra la hoja abierta', (tester) async {
    await _app(tester, inicial: Seccion.cuenta);
    irA(Seccion.mapa);
    await _asentar(tester);
    await tester.tap(find.text('2 historias en esta zona'));
    await _asentar(tester);
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    await tester.binding.handlePopRoute();
    await _asentar(tester);
    expect(find.byType(FichaHistoria), findsNothing);
  });

  testWidgets('sin permiso, /revisar es el mapa', (tester) async {
    await _app(tester, inicial: Seccion.revisar, rol: 'contributor');
    expect(_seccionDeLaShell(tester), Seccion.mapa);
  });

  testWidgets('al perder el permiso en «Por revisar», la shell pasa al mapa', (tester) async {
    final api = await _app(tester, inicial: Seccion.revisar, rol: 'curator');
    expect(_seccionDeLaShell(tester), Seccion.revisar);
    await api.logout();
    await tester.pump(const Duration(milliseconds: 100));
    await _asentar(tester);
    expect(_seccionDeLaShell(tester), Seccion.mapa);
  });
}
