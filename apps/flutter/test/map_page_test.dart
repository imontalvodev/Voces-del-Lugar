import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/pages/map_page.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/barra_anos.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/ficha.dart';

Map<String, dynamic> _historia(
  int i, {
  String place = 'plaza',
  String name = 'Plaza Mayor',
  bool audio = false,
  int? year = 1950,
  double lat = 40.2,
  double lng = -3.7,
  bool aproximado = false,
}) => {
  'id': 's$i',
  'number': i,
  'title': 'Historia $i',
  'narrator_name': 'Carmen Ruiz',
  'narrator_relation': 'abuela',
  'decade_approx': year,
  'license': 'CC-BY-SA-4.0',
  'status': 'published',
  'place': {'id': place, 'name': name, 'latitude': lat, 'longitude': lng, 'approximate': aproximado},
  'media': [
    if (audio) {'id': 'm$i', 'url': '/api/v1/media/m$i', 'duration_seconds': 252},
  ],
};

/// Otro sitio lo bastante lejos para que no se junte con la plaza.
Map<String, dynamic> _ancha(int i, {int? year}) =>
    _historia(i, place: 'ancha', name: 'Calle Ancha', lat: 42.2, year: year ?? 1950);

class _Llamadas {
  final pedidas = <bool>[];
  final contadas = <LatLng?>[];
  final nombres = <String?>[];
  final aproximados = <bool>[];
  var permiso = 'denied';
  var ajustes = 0;
  var cuenta = 0;
}

Future<_Llamadas> _mapa(
  WidgetTester tester, {
  List<Map<String, dynamic>> historias = const [],
  Size ventana = const Size(412, 915),
  bool sinRed = false,
  LatLng? posicion,
  String permiso = 'denied',
  List<Map<String, dynamic>> lugares = const [],
  Future<LatLng?>? espera,
}) async {
  SharedPreferences.setMockInitialValues({
    'mapa_centro': ['40.2', '-3.7', '6.0'],
  });
  tester.view.physicalSize = ventana;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = _Llamadas()..permiso = permiso;
  final api = VocesApi(
    client: MockClient((request) async {
      if (sinRed) throw http.ClientException('sin red');
      if (request.url.path.endsWith('/geocode')) return http.Response(jsonEncode(lugares), 200);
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
          onLeaveStory: (punto, [nombre, aproximado = false]) {
            llamadas.contadas.add(punto);
            llamadas.nombres.add(nombre);
            llamadas.aproximados.add(aproximado);
          },
          onCuenta: () => llamadas.cuenta++,
          permiso: () async => llamadas.permiso,
          abrirAjustes: () async => llamadas.ajustes++,
          locate: ({bool ask = true}) async {
            llamadas.pedidas.add(ask);
            return espera ?? posicion;
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return llamadas;
}

/// Toca y deja pasar la espera del doble toque y la recarga tras el vuelo.
Future<void> _tocar(WidgetTester tester, Finder que) async {
  await tester.tap(que);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

MapController _camara(WidgetTester tester) => tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;

void main() {
  testWidgets('sin componer no pide nada y carga al tener tamaño', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final pedidas = <Uri>[];
    final api = VocesApi(
      client: MockClient((request) async {
        pedidas.add(request.url);
        return http.Response('[]', 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        initialRoute: '/historia',
        routes: {
          '/': (_) => Scaffold(
            body: MapPage(
              api: api,
              conTeselas: false,
              onLeaveStory: (punto, [nombre, aproximado = false]) {},
              onCuenta: () {},
              permiso: () async => 'denied',
              abrirAjustes: () async {},
              locate: ({bool ask = true}) async => null,
            ),
          ),
          '/historia': (_) => const Scaffold(body: Text('historia')),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(pedidas, isEmpty);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(pedidas, isNotEmpty);
    expect(find.text('Volver a intentarlo'), findsNothing);
  });

  testWidgets('elegir un lugar buscado descarta la ubicación pendiente', (tester) async {
    final posicion = Completer<LatLng?>();
    await _mapa(
      tester,
      permiso: 'whileInUse',
      espera: posicion.future,
      lugares: [
        {'label': 'Lavapiés, Centro, Madrid', 'latitude': 40.4, 'longitude': -3.7, 'kind': 'suburb'},
      ],
    );
    await tester.enterText(find.byType(TextField), 'Lav');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Lavapiés'));
    posicion.complete(const LatLng(41.8, -2.4));
    await tester.pumpAndSettle();
    expect(_camara(tester).camera.center.latitude, closeTo(40.4, 0.05));
  });

  testWidgets('con mil historias dice que hay más', (tester) async {
    await _mapa(tester, historias: [for (var i = 0; i < 1000; i++) _historia(i)]);
    expect(find.text('Más de 1000 historias en esta zona'), findsOneWidget);
  });

  testWidgets('la hoja sigue al salir de pantalla y se cierra si el sitio se retira', (tester) async {
    final historias = [_historia(1)];
    await _mapa(tester, historias: historias);
    await _tocar(tester, find.byType(Chincheta));
    historias.clear();
    final mapa = tester.state<MapPageState>(find.byType(MapPage));
    _camara(tester).move(const LatLng(43, -8), 15);
    mapa.reload();
    await tester.pumpAndSettle();
    expect(find.text('Contar otra de este sitio'), findsOneWidget);
    _camara(tester).move(const LatLng(40.2, -3.7), 15);
    mapa.reload();
    await tester.pumpAndSettle();
    expect(find.text('Contar otra de este sitio'), findsNothing);
  });

  testWidgets('un gesto detiene el vuelo', (tester) async {
    await _mapa(tester);
    tester.state<MapPageState>(find.byType(MapPage)).mostrarLugar('plaza', const LatLng(43, -8));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(find.byType(FlutterMap), const Offset(60, 0));
    final centro = _camara(tester).camera.center;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(_camara(tester).camera.center, centro);
  });

  testWidgets('una chincheta por lugar con su recuento', (tester) async {
    await _mapa(tester, historias: [_historia(1), _historia(2), _ancha(3)]);
    expect(find.byType(Chincheta), findsNWidgets(2));
    expect(find.bySemanticsLabel('Plaza Mayor: 2 historias'), findsOneWidget);
    expect(find.bySemanticsLabel('Calle Ancha: 1 historia'), findsOneWidget);
    expect(find.text('3 historias en esta zona'), findsOneWidget);
    expect(find.text('© OpenMapTiles © OpenStreetMap'), findsOneWidget);
    expect(find.byTooltip('Acercar'), findsNothing);
  });

  testWidgets('al tocar una chincheta se ven las historias del sitio', (tester) async {
    final llamadas = await _mapa(tester, historias: [_historia(1, audio: true), _historia(2)]);
    await _tocar(tester, find.byType(Chincheta));
    expect(find.text('Plaza Mayor'), findsWidgets);
    expect(find.text('2 historias'), findsOneWidget);
    expect(find.text('Historia 1'), findsOneWidget);
    expect(find.text('4:12'), findsOneWidget);
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(find.text('Contar una'), findsNothing);
    await _tocar(tester, find.text('Contar otra de este sitio'));
    expect(llamadas.contadas, [const LatLng(40.2, -3.7)]);
    expect(llamadas.nombres, ['Plaza Mayor']);
    await _tocar(tester, find.byTooltip('Cerrar'));
    // Queda la que se destaca bajo la barra de años.
    expect(find.byType(FichaHistoria), findsOneWidget);
    expect(find.byType(BarraAnos), findsOneWidget);
  });

  testWidgets('solo un lugar aproximado elegido enseña su zona', (tester) async {
    await _mapa(tester, historias: [_historia(1, aproximado: true), _ancha(2)]);
    expect(find.bySubtype<CircleLayer>(), findsNothing);
    await _tocar(tester, find.bySemanticsLabel('Plaza Mayor: 1 historia'));
    expect(find.bySubtype<CircleLayer>(), findsOneWidget);
    expect(find.text('Zona aproximada'), findsOneWidget);
    tester.state<MapPageState>(find.byType(MapPage)).mostrarLugar('ancha', const LatLng(42.2, -3.7));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Contar otra de este sitio'), findsOneWidget);
    expect(find.bySubtype<CircleLayer>(), findsNothing);
    expect(find.text('Zona aproximada'), findsNothing);
  });

  testWidgets('«Contar otra de este sitio» dice si el sitio es aproximado', (tester) async {
    final llamadas = await _mapa(tester, historias: [_historia(1, aproximado: true), _ancha(2)]);
    await _tocar(tester, find.bySemanticsLabel('Plaza Mayor: 1 historia'));
    await _tocar(tester, find.text('Contar otra de este sitio'));
    tester.state<MapPageState>(find.byType(MapPage)).mostrarLugar('ancha', const LatLng(42.2, -3.7));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Contar otra de este sitio'));
    expect(llamadas.nombres, ['Plaza Mayor', 'Calle Ancha']);
    expect(llamadas.aproximados, [true, false]);
  });

  testWidgets('la franja de la hoja abre las historias de la zona', (tester) async {
    await _mapa(tester, historias: [_historia(1), _ancha(2)]);
    await _tocar(tester, find.text('Ver la lista'));
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(find.text('Contar una'), findsNothing);
    await _tocar(tester, find.text('Cerrar la lista'));
    expect(find.byType(FichaHistoria), findsOneWidget);
    expect(find.text('Contar una'), findsOneWidget);
  });

  testWidgets('sin conexión lo dice con «Volver a intentarlo»', (tester) async {
    await _mapa(tester, sinRed: true);
    expect(find.text('No hay conexión'), findsOneWidget);
    expect(find.text('Volver a intentarlo'), findsOneWidget);
  });

  testWidgets('«Aquí» explica antes de pedir la ubicación y respeta «Ahora no»', (tester) async {
    final llamadas = await _mapa(tester);
    await tester.tap(find.bySemanticsLabel('Ir a donde estoy'));
    await tester.pumpAndSettle();
    expect(find.text('Para llevarte a donde estás'), findsOneWidget);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(llamadas.pedidas, isEmpty);
  });

  testWidgets('si se deniega, dice dónde dar permiso y ofrece abrir Ajustes', (tester) async {
    final llamadas = await _mapa(tester);
    await tester.tap(find.bySemanticsLabel('Ir a donde estoy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(llamadas.pedidas, [true]);
    expect(find.text('No sabemos dónde estás'), findsOneWidget);
    expect(find.textContaining('Ajustes › Aplicaciones › Voces del Lugar › Permisos › Ubicación'), findsOneWidget);
    await tester.tap(find.text('Abrir Ajustes'));
    expect(llamadas.ajustes, 1);
  });

  testWidgets('con el permiso ya dado no pregunta y avisa de que te enseña dónde estás', (tester) async {
    final llamadas = await _mapa(tester, permiso: 'whileInUse', posicion: const LatLng(41.8, -2.4));
    llamadas.pedidas.clear();
    await tester.tap(find.bySemanticsLabel('Ir a donde estoy'));
    await tester.pumpAndSettle();
    expect(find.text('Para llevarte a donde estás'), findsNothing);
    expect(llamadas.pedidas, [false]);
    expect(find.text('Te mostramos dónde estás.'), findsOneWidget);
  });

  testWidgets('buscar un lugar enseña los encontrados y elegir uno los cierra', (tester) async {
    await _mapa(
      tester,
      lugares: [
        {'label': 'Lavapiés, Centro, Madrid', 'latitude': 40.4, 'longitude': -3.7, 'kind': 'suburb'},
      ],
    );
    await tester.enterText(find.byType(TextField), 'Lav');
    await tester.pump();
    expect(find.text('Buscando…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Lavapiés'), findsOneWidget);
    expect(find.text('Barrio · Centro, Madrid'), findsOneWidget);
    await tester.tap(find.text('Lavapiés'));
    await tester.pumpAndSettle();
    expect(find.text('Barrio · Centro, Madrid'), findsNothing);
  });

  testWidgets('tocar un sitio vacío ofrece contar su historia', (tester) async {
    final llamadas = await _mapa(tester);
    expect(find.text('Aquí todavía no hay historias'), findsOneWidget);
    await tester.tapAt(const Offset(206, 450));
    // flutter_map espera por si es un doble toque antes de dar el toque simple.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('¿Pasó algo aquí?'), findsOneWidget);
    expect(find.text('Cuéntalo y quedará marcado en el mapa.'), findsOneWidget);
    expect(find.byType(PinNuevo), findsOneWidget);
    expect(find.text('Contar una'), findsNothing);
    await tester.tap(find.text('Contarlo aquí'));
    expect(llamadas.contadas.single, isNotNull);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(PinNuevo), findsNothing);
  });

  testWidgets('en escritorio, panel con las historias de la zona', (tester) async {
    await _mapa(tester, ventana: const Size(1440, 1000), historias: [_historia(1), _historia(2)]);
    expect(find.text('2 historias en esta zona'), findsOneWidget);
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(find.text('Cerrar la lista'), findsNothing);
    expect(find.byTooltip('Ir a donde estoy'), findsOneWidget);
    expect(find.byTooltip('Acercar'), findsOneWidget);
    expect(find.text('© OpenMapTiles © OpenStreetMap'), findsOneWidget);
  });

  testWidgets('en escritorio sin historias explica cómo contar una', (tester) async {
    await _mapa(tester, ventana: const Size(1440, 1000));
    expect(find.text('Toca el mapa en el sitio donde pasó algo para contarlo.'), findsOneWidget);
  });

  testWidgets('elegir una década cambia el mapa y el recuento, y se puede quitar', (tester) async {
    await _mapa(tester, historias: [_historia(1), _historia(2), _ancha(3, year: 1965)]);
    await _tocar(tester, find.text('60'));
    expect(find.byType(Chincheta), findsOneWidget);
    expect(find.text('1 historia en esta zona'), findsOneWidget);
    await _tocar(tester, find.text('Todos'));
    expect(find.byType(Chincheta), findsNWidgets(2));
    expect(find.text('3 historias en esta zona'), findsOneWidget);
  });

  testWidgets('los sitios cercanos se agrupan y tocar el montón acerca el mapa', (tester) async {
    // Alta: en una baja el centro del mapa queda detrás de los botones.
    await _mapa(
      tester,
      ventana: const Size(412, 1300),
      historias: [
        _historia(1),
        _historia(2, place: 'ancha', name: 'Calle Ancha', lng: -3.6),
      ],
    );
    expect(find.byType(Monton), findsOneWidget);
    expect(find.byType(Chincheta), findsNothing);
    await _tocar(tester, find.byType(Monton));
    expect(find.byType(Monton), findsNothing);
    expect(find.byType(Chincheta), findsNWidgets(2));
  });

  testWidgets('un grupo que no se puede separar abre su lista', (tester) async {
    // Alta: en una baja el centro del mapa queda detrás de los botones.
    await _mapa(
      tester,
      ventana: const Size(412, 1300),
      historias: [
        _historia(1),
        _historia(2, place: 'fuente', name: 'La Fuente'),
        _ancha(3),
      ],
    );
    await _tocar(tester, find.byType(Monton));
    expect(find.text('2 historias en este punto'), findsOneWidget);
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(find.text('Historia 3'), findsNothing);
  });

  testWidgets('el botón de cuenta abre la cuenta', (tester) async {
    final llamadas = await _mapa(tester);
    await tester.tap(find.byTooltip('Tu cuenta'));
    expect(llamadas.cuenta, 1);
  });

  testWidgets('«Contar una» de lejos no marca ningún sitio', (tester) async {
    final llamadas = await _mapa(tester);
    await tester.tap(find.text('Contar una'));
    expect(llamadas.contadas, [null]);
  });

  for (final ventana in const [Size(360, 640), Size(1280, 800)]) {
    testWidgets('sin desbordes a ${ventana.width.toInt()} con la letra al doble', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _mapa(tester, ventana: ventana, historias: [_historia(1, audio: true), _historia(2), _ancha(3)]);
      expect(tester.takeException(), isNull);
      if (ventana.width < 1024) {
        await tester.ensureVisible(find.text('Ver la lista'));
        await _tocar(tester, find.text('Ver la lista'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Cerrar la lista'));
        await _tocar(tester, find.text('Cerrar la lista'));
      }
      tester.state<MapPageState>(find.byType(MapPage)).mostrarLugar('plaza', const LatLng(40.2, -3.7));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('con el teclado abierto solo queda el buscador', (tester) async {
    await _mapa(tester);
    final campo = tester.state(find.byType(EditableText));
    expect(find.text('Contar una'), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    // El mismo campo: si se rehiciera, el teclado se cerraría solo.
    expect(tester.state(find.byType(EditableText)), same(campo));
    expect(find.text('Contar una'), findsNothing);
    expect(find.byType(BarraAnos), findsNothing);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.text('Contar una'), findsOneWidget);
  });
}
