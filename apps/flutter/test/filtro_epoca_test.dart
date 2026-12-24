import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap;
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
import 'package:voces/ui/buscador.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/cosas.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/placa.dart';

Map<String, dynamic> _historia(int i, int? year, {String? sitio, double lng = -3.7}) => {
  'id': 's$i',
  'number': i,
  'title': 'Historia $i',
  'narrator_name': 'Carmen Ruiz',
  'decade_approx': year,
  'license': 'CC-BY-SA-4.0',
  'status': 'published',
  'place': {'id': sitio ?? 'plaza', 'name': 'Plaza Mayor', 'latitude': 40.2, 'longitude': lng},
  'media': <Object>[],
};

/// Una por cada lado de cada límite y una sin fecha.
final _todas = [
  for (final (i, year) in const [1939, 1940, 1959, 1960, 1979, 1980, 1999, 2000, null].indexed) _historia(i + 1, year),
];

/// La cifra que se toca, el nombre de la época y las historias suyas.
const _porEpoca = [
  ('<40', 'Antes de 1940', [1]),
  ('40', 'Años 40', [2]),
  ('50', 'Años 50', [3]),
  ('60', 'Años 60', [4]),
  ('70', 'Años 70', [5]),
  ('80', 'Años 80', [6]),
  ('90', 'Años 90', [7]),
  ('00', 'Década de 2000', [8]),
  ('Sin fecha', 'Sin fecha', [9]),
];

/// Alta, para que el panel de escritorio componga todas las fichas.
const _alta = Size(1440, 3000);

Future<void> _mapa(WidgetTester tester, List<Map<String, dynamic>> historias, {Size ventana = _alta}) async {
  SharedPreferences.setMockInitialValues({
    'mapa_centro': ['40.2', '-3.7', '6.0'],
  });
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

bool _marcado(WidgetTester tester, String boton) => tester.widget<PlacaPulsable>(_pildora(boton)).seleccionado!;

void main() {
  testWidgets('cada época respeta sus límites', (tester) async {
    await _mapa(tester, _todas);
    expect(find.text('Todos los años'), findsOneWidget);
    expect(find.text('9 historias en esta zona'), findsOneWidget);
    for (final (cifra, nombre, suyas) in _porEpoca) {
      await _tocar(tester, find.text(cifra).first);
      expect(find.text(nombre), findsWidgets);
      expect(find.byType(FichaHistoria), findsNWidgets(suyas.length), reason: nombre);
      for (final i in suyas) {
        expect(find.text('Historia $i'), findsOneWidget, reason: nombre);
      }
      expect(find.text('${recuentoHistorias(suyas.length)} en esta zona'), findsOneWidget, reason: nombre);
    }
    await _tocar(tester, _pildora('Todos'));
    expect(find.byType(FichaHistoria), findsNWidgets(9));
  });

  testWidgets('los botones dicen lo que está elegido', (tester) async {
    await _mapa(tester, _todas);
    expect([_marcado(tester, 'Todos'), _marcado(tester, 'Sin fecha')], [true, false]);
    await _tocar(tester, _pildora('Sin fecha'));
    expect([_marcado(tester, 'Todos'), _marcado(tester, 'Sin fecha')], [false, true]);
    await _tocar(tester, find.text('60'));
    expect([_marcado(tester, 'Todos'), _marcado(tester, 'Sin fecha')], [false, false]);
  });

  testWidgets('sin historias sin fecha no se ofrece ese botón', (tester) async {
    await _mapa(tester, [_historia(1, 1950)]);
    expect(find.text('Sin fecha'), findsNothing);
  });

  testWidgets('una década vacía lo dice y deja las demás en gris', (tester) async {
    await _mapa(tester, [_historia(1, 1950), _historia(2, 1970, sitio: 'ancha', lng: -1)]);
    Finder apagadas() => find.byWidgetPredicate((w) => w is DibujoCosa && w.apagada);
    expect(apagadas(), findsNothing);
    await _tocar(tester, find.text('50'));
    expect(find.byType(Chincheta), findsOneWidget);
    expect(apagadas(), findsOneWidget);
    await _tocar(tester, find.text('90'));
    expect(find.text('Aquí nadie ha contado nada de entonces'), findsOneWidget);
    expect(find.byType(Chincheta), findsNothing);
    expect(find.byType(FichaHistoria), findsNothing);
    expect(apagadas(), findsNWidgets(2));
  });

  testWidgets('si la elegida queda tapada, el mapa se aleja; si se ve, no se mueve', (tester) async {
    // En el móvil, a zoom 6, los dos sitios de los 70 caen pegados a los bordes.
    await _mapa(tester, [
      _historia(1, 1950),
      _historia(2, 1970, sitio: 'oeste', lng: -7.9),
      _historia(3, 1970, sitio: 'este', lng: 0.5),
    ], ventana: const Size(412, 915));
    double zoom() => tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!.camera.zoom;
    final antes = zoom();
    await _tocar(tester, find.text('70'));
    expect(zoom(), lessThan(antes));
    final despues = zoom();
    await _tocar(tester, find.text('70'));
    expect(zoom(), despues);
  });

  testWidgets('si se arrastra el mapa justo después de elegir, no se recoloca', (tester) async {
    await _mapa(tester, [
      _historia(1, 1950),
      _historia(2, 1970, sitio: 'oeste', lng: -7.9),
      _historia(3, 1970, sitio: 'este', lng: 0.5),
    ], ventana: const Size(412, 915));
    LatLng centro() => tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!.camera.center;
    await tester.tap(find.text('70'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.dragFrom(const Offset(200, 200), const Offset(0, 60));
    await tester.pump();
    final alSoltar = centro();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(centro(), alSoltar);
  });

  testWidgets('ir a un sitio concreto quita la época elegida', (tester) async {
    await _mapa(tester, [_historia(1, 1950), _historia(2, 1970)]);
    await _tocar(tester, find.text('90'));
    tester.state<MapPageState>(find.byType(MapPage)).mostrarLugar('plaza', const LatLng(40.2, -3.7));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(FichaHistoria), findsNWidgets(2));
  });

  testWidgets('elegir una historia en el buscador la abre', (tester) async {
    await _mapa(tester, [_historia(1, 1950)], ventana: const Size(412, 915));
    await tester.enterText(find.byType(TextField), 'Hist');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await _tocar(tester, find.descendant(of: find.byType(BuscadorLugares), matching: find.text('Historia 1')));
    expect(find.byType(StoryPage), findsOneWidget);
  });

  testWidgets('con letra muy grande la barra se puede usar', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _mapa(tester, _todas, ventana: const Size(412, 600));
    expect(tester.takeException(), isNull);
    await _tocar(tester, _pildora('Sin fecha'));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_pildora('Sin fecha')).height, greaterThanOrEqualTo(48));
    expect(find.text('1 historia en esta zona'), findsOneWidget);
  });
}
