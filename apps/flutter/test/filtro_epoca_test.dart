import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/pages/map_page.dart';
import 'package:voces/pages/story_page.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/placa.dart';

Map<String, dynamic> _historia(int i, int? year, {String category = 'anecdota'}) => {
  'id': 's$i',
  'number': i,
  'title': 'Historia $i',
  'narrator_name': 'Carmen Ruiz',
  'decade_approx': year,
  'license': 'CC-BY-SA-4.0',
  'status': 'published',
  'category': category,
  'place': {'id': 'plaza', 'name': 'Plaza Mayor', 'latitude': 40.2, 'longitude': -3.7},
  'media': <Object>[],
};

/// Una por cada lado de cada límite y una sin fecha.
final _todas = [
  for (final (i, year) in const [1939, 1940, 1959, 1960, 1979, 1980, 1999, 2000, null].indexed) _historia(i + 1, year),
];

const _porEpoca = {
  'Antes de 1940': [1],
  'Años 40 y 50': [2, 3],
  'Años 60 y 70': [4, 5],
  'Años 80 y 90': [6, 7],
  'Desde 2000': [8],
  'Sin fecha': [9],
};

/// Alta, para que el panel de escritorio componga todas las fichas.
const _alta = Size(1440, 3000);

Future<void> _mapa(WidgetTester tester, List<Map<String, dynamic>> historias, {Size ventana = _alta}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = ventana;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = VocesApi(
    client: MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/geocode')) return http.Response('[]', 200);
      if (path.endsWith('/stories/s1')) return http.Response('{}', 404);
      return http.Response(jsonEncode(historias), 200);
    }),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: vdlTheme(VdlColors.claro, Brightness.light),
      home: Scaffold(
        body: MapPage(
          api: api,
          conTeselas: false,
          onLeaveStory: (punto, [nombre, aproximado = false]) {},
          onCuenta: () {},
          permiso: () async => 'denied',
          locate: ({bool ask = true}) async => null,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, Finder que) async {
  await tester.ensureVisible(que);
  await tester.pumpAndSettle();
  await tester.tap(que);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

Finder _pildora(String texto) => find.widgetWithText(PlacaPulsable, texto);

/// La fila de la hoja: va por encima de la píldora en el árbol.
Future<void> _elegir(WidgetTester tester, String pildora, String opcion) async {
  await _tocar(tester, _pildora(pildora));
  await _tocar(tester, _pildora(opcion).last);
}

void _enLaHoja(String opcion, int n) => expect(
  find.descendant(of: _pildora(opcion).last, matching: find.text('$n')),
  findsOneWidget,
  reason: opcion,
);

void main() {
  testWidgets('cada época respeta sus límites', (tester) async {
    await _mapa(tester, _todas);
    var actual = 'Época';
    for (final MapEntry(key: epoca, value: suyas) in _porEpoca.entries) {
      await _elegir(tester, actual, epoca);
      actual = epoca;
      expect(find.byType(FichaHistoria), findsNWidgets(suyas.length), reason: epoca);
      for (final i in suyas) {
        expect(find.text('Historia $i'), findsOneWidget, reason: epoca);
      }
      expect(find.text('${recuentoHistorias(suyas.length)} en esta zona'), findsOneWidget, reason: epoca);
    }
  });

  testWidgets('la hoja cuenta las historias de cada opción y marca la elegida', (tester) async {
    await _mapa(tester, _todas);
    await _tocar(tester, _pildora('Época'));
    _enLaHoja('Cualquiera', 9);
    for (final MapEntry(key: epoca, value: suyas) in _porEpoca.entries) {
      _enLaHoja(epoca, suyas.length);
    }
    expect(tester.widget<PlacaPulsable>(_pildora('Cualquiera')).seleccionado, isTrue);
    expect(tester.widget<PlacaPulsable>(_pildora('Sin fecha')).seleccionado, isFalse);
  });

  testWidgets('la píldora activa lleva su nombre y «Cualquiera» la quita', (tester) async {
    await _mapa(tester, _todas);
    await _elegir(tester, 'Época', 'Desde 2000');
    expect(find.text('Época'), findsNothing);
    expect(tester.widget<PlacaPulsable>(_pildora('Desde 2000')).seleccionado, isTrue);
    await _elegir(tester, 'Desde 2000', 'Cualquiera');
    expect(tester.widget<PlacaPulsable>(_pildora('Época')).seleccionado, isFalse);
    expect(find.text('9 historias en esta zona'), findsOneWidget);
  });

  testWidgets('se combina con el tipo y dice cuándo no queda nada', (tester) async {
    await _mapa(tester, [_historia(1, 1950), _historia(2, 1950, category: 'leyenda'), _historia(3, 1970)]);
    await _tocar(tester, _pildora('Leyenda').first);
    await _tocar(tester, _pildora('Época'));
    _enLaHoja('Cualquiera', 1);
    _enLaHoja('Años 40 y 50', 1);
    _enLaHoja('Años 60 y 70', 0);
    await _tocar(tester, _pildora('Años 40 y 50'));
    expect(find.text('1 historia en esta zona'), findsOneWidget);
    expect(find.text('Historia 2'), findsOneWidget);
    expect(find.text('Historia 1'), findsNothing);
    await _elegir(tester, 'Años 40 y 50', 'Años 60 y 70');
    expect(find.text('Aquí no hay ninguna con esos filtros'), findsOneWidget);
    expect(find.byType(Chincheta), findsNothing);
    expect(find.byType(FichaHistoria), findsNothing);
  });

  testWidgets('ir a un sitio concreto quita los dos filtros', (tester) async {
    await _mapa(tester, [_historia(1, 1950), _historia(2, 1970, category: 'leyenda')]);
    await _tocar(tester, _pildora('Leyenda').first);
    await _elegir(tester, 'Época', 'Desde 2000');
    tester.state<MapPageState>(find.byType(MapPage)).mostrarLugar('plaza', const LatLng(40.2, -3.7));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(tester.widget<PlacaPulsable>(_pildora('Época')).seleccionado, isFalse);
    expect(tester.widget<PlacaPulsable>(_pildora('Leyenda').first).seleccionado, isFalse);
  });

  testWidgets('elegir una historia en el buscador la abre', (tester) async {
    await _mapa(tester, [_historia(1, 1950)], ventana: const Size(412, 915));
    await tester.enterText(find.byType(TextField), 'Hist');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Historia 1'));
    expect(find.byType(StoryPage), findsOneWidget);
    // El fondo del mapa no se puede dibujar en las pruebas.
    expect(tester.takeException(), isUnsupportedError);
  });

  testWidgets('con letra muy grande la hoja se desplaza y se puede elegir la última', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _mapa(tester, _todas, ventana: const Size(412, 600));
    await _tocar(tester, _pildora('Época'));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_pildora('Sin fecha')).height, greaterThanOrEqualTo(48));
    await _tocar(tester, _pildora('Sin fecha'));
    expect(tester.takeException(), isNull);
    expect(find.text('1 historia en esta zona'), findsOneWidget);
  });
}
