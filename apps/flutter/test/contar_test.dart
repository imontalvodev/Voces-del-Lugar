import 'dart:async';
import 'dart:convert';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/avisos_push.dart';
import 'package:voces/borrador.dart';
import 'package:voces/pages/contar_page.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/permisos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/buscador.dart';
import 'package:voces/ui/cosas.dart';
import 'package:voces/ui/placa.dart';

import 'apoyo/canal_falso.dart';

class _Llamadas {
  late VocesApi api;
  final peticiones = <http.Request>[];
  var salidas = 0;
  var verLoHecho = 0;
}

Future<_Llamadas> _asistente(
  WidgetTester tester, {
  bool conCuenta = true,
  String estado = 'pending_review',
  FutureOr<http.Response?> Function(http.Request request)? responder,
  Borrador? borrador,
  GlobalKey<ContarPageState>? clave,
}) async {
  SharedPreferences.setMockInitialValues({});
  await borrador?.guardar();
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = _Llamadas();
  final api = VocesApi(
    client: MockClient((request) async {
      // Las personas ya conocidas se piden aparte, al llegar al paso 3.
      if (request.url.path.endsWith('/people/known')) return http.Response('[]', 200);
      llamadas.peticiones.add(request);
      final propia = await responder?.call(request);
      if (propia != null) return propia;
      final cuerpo = request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'id': 'nueva',
          'number': 197,
          'title': cuerpo['title'] ?? 'Título',
          'narrator_name': cuerpo['narrator_name'],
          'narrator_relation': cuerpo['narrator_relation'],
          'narrator_deceased': cuerpo['narrator_deceased'] ?? false,
          'license': cuerpo['license'] ?? 'CC-BY-SA-4.0',
          'status': estado,
          'category': cuerpo['category'] ?? 'otro',
          'decade_approx': cuerpo['decade_approx'],
          'place': {'id': 'p', 'name': 'La fuente', 'latitude': 40.2, 'longitude': -3.7},
          'media': [],
        }),
        201,
      );
    }),
  );
  if (conCuenta) api.account = Account(token: 't', id: 'u1', displayName: 'Ana', role: 'contributor', email: 'a@b.c');
  llamadas.api = api;
  await tester.pumpWidget(
    ApiScope(
      api: api,
      child: MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        home: ContarPage(
          key: clave,
          api: api,
          conTeselas: false,
          permisoMicro: () async => EstadoPermiso.concedido,
          onSalir: () => llamadas.salidas++,
          onVerLoHecho: () => llamadas.verLoHecho++,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return llamadas;
}

Future<void> _pulsar(WidgetTester tester, String texto) async {
  final boton = find.text(texto).last;
  await tester.ensureVisible(boton);
  await tester.pumpAndSettle();
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _marcarSitio(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Un micrófono de mentira: «graba» en un archivo de verdad del directorio temporal.
class _MicroFalso extends RecordPlatform {
  _MicroFalso(this.dir);

  final Directory dir;
  String? ruta;
  var paradas = 0;

  @override
  Future<void> create(String recorderId) async {}
  @override
  Future<bool> hasPermission(String recorderId, {bool request = true}) async => true;
  @override
  Future<void> start(String recorderId, RecordConfig config, {required String path}) async => ruta = path;
  @override
  Future<String?> stop(String recorderId) async {
    paradas++;
    final r = ruta;
    if (r != null) File(r).writeAsBytesSync(Uint8List.fromList([1, 2, 3]));
    return r;
  }

  @override
  Future<void> pause(String recorderId) async {}
  @override
  Future<void> resume(String recorderId) async {}
  @override
  Future<bool> isRecording(String recorderId) async => ruta != null;
  @override
  Future<bool> isPaused(String recorderId) async => false;
  @override
  Future<void> dispose(String recorderId) async {}
  @override
  Future<void> cancel(String recorderId) async {}
  @override
  Future<Amplitude> getAmplitude(String recorderId) async => Amplitude(current: -20, max: -10);
  @override
  Future<bool> isEncoderSupported(String recorderId, AudioEncoder encoder) async => true;
  @override
  Future<List<InputDevice>> listInputDevices(String recorderId) async => [];
  @override
  Future<Stream<Uint8List>> startStream(String recorderId, RecordConfig config) async => const Stream.empty();
  @override
  Stream<RecordState> onStateChanged(String recorderId) => const Stream.empty();
  @override
  void setOnConfigChanged(String recorderId, void Function(RecordConfig config)? handler) {}
}

/// Del sitio a la historia, pasando por la cosa y por cuándo pasó. Si algo no
/// deja salir del primer paso, se queda en él.
Future<void> _aLaHistoria(WidgetTester tester, {String cosa = 'Pan', String? epoca}) async {
  await _pulsar(tester, 'Seguir');
  if (find.text('¿Qué cosa la recuerda?').evaluate().isEmpty) return;
  await _pulsar(tester, cosa);
  await _pulsar(tester, 'Seguir');
  if (epoca != null) await _pulsar(tester, epoca);
  await _pulsar(tester, 'Seguir');
}

/// Rellena los seis pasos con una historia escrita y llega a «Guardar».
Future<void> _rellenar(WidgetTester tester) async {
  await _marcarSitio(tester);
  await tester.enterText(find.byType(TextField).last, 'La fuente');
  await _aLaHistoria(tester);
  await _pulsar(tester, 'Escribir');
  await tester.enterText(find.byType(TextField).at(0), 'Aquel invierno se heló la fuente.');
  await tester.enterText(find.byType(TextField).at(1), 'La noche que se heló la fuente');
  await _pulsar(tester, 'Seguir');
  await _pulsar(tester, 'Seguir');
  await _pulsar(tester, 'Quien la cuenta');
  await _pulsar(tester, 'Quien la cuenta me ha dado permiso para publicarla');
}

void main() {
  testWidgets('con solo la zona se envía el punto redondeado', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    final llamadas = await _asistente(tester, clave: clave);
    await clave.currentState!.empezarEn(const LatLng(40.34567, -3.61234), 'El barrio');
    await tester.pumpAndSettle();
    await _pulsar(tester, 'Mostrar solo la zona');
    await _aLaHistoria(tester);
    await _pulsar(tester, 'Escribir');
    await tester.enterText(find.byType(TextField).at(0), 'Allí se lavaba.');
    await tester.enterText(find.byType(TextField).at(1), 'El lavadero viejo');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Quien la cuenta');
    await _pulsar(tester, 'Quien la cuenta me ha dado permiso para publicarla');
    await _pulsar(tester, 'Guardar la historia');

    final cuerpo = jsonDecode(llamadas.peticiones.single.body) as Map<String, dynamic>;
    final lugar = cuerpo['place'] as Map;
    expect(lugar['approximate'], isTrue);
    expect([lugar['latitude'], lugar['longitude']], [40.35, -3.61]);
  });

  testWidgets('la opción de quien la cuenta se envía como consent_by', (tester) async {
    final llamadas = await _asistente(tester);
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');

    final cuerpo = jsonDecode(llamadas.peticiones.single.body) as Map<String, dynamic>;
    expect(cuerpo['consent_by'], 'narrator');
  });

  testWidgets('con fallecido solo cabe la familia', (tester) async {
    await _asistente(tester);
    await _rellenar(tester);
    await _pulsar(tester, 'Atrás');
    await _pulsar(tester, 'Ya ha fallecido');
    await _pulsar(tester, 'Seguir');

    expect(find.text('Su familia'), findsOneWidget);
    expect(find.text('Quien la cuenta'), findsNothing);
    expect(find.text('Es mi propia historia'), findsNothing);
    // El permiso que se marcó era otro: hay que volver a darlo.
    final casilla = find.widgetWithText(Casilla, 'Su familia me ha dado permiso para publicarla');
    expect(tester.widget<Casilla>(casilla).marcada, isFalse);
  });

  testWidgets('sin decir quién da el permiso no se guarda', (tester) async {
    final llamadas = await _asistente(tester);
    await _rellenar(tester);
    await _pulsar(tester, 'Atrás');
    await _pulsar(tester, 'Ya ha fallecido');
    await _pulsar(tester, 'Ya ha fallecido');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Guardar la historia');

    expect(find.text('Elige quién da el permiso.'), findsOneWidget);
    expect(llamadas.peticiones, isEmpty);
  });
  testWidgets('el asistente completo guarda la historia con todo lo contado', (tester) async {
    final llamadas = await _asistente(tester);
    expect(find.text('¿Dónde pasó?'), findsOneWidget);
    expect(find.bySemanticsLabel('Paso 1 de 6: Sitio'), findsOneWidget);

    await _aLaHistoria(tester);
    expect(find.text('Acerca el mapa hasta ver la calle.'), findsOneWidget);
    expect(find.text('Escribe el nombre del sitio.'), findsOneWidget);

    await _marcarSitio(tester);
    expect(find.text('Sitio marcado'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await _aLaHistoria(tester, cosa: 'Tren', epoca: 'Años 50');

    expect(find.text('Cuéntala'), findsOneWidget);
    await _pulsar(tester, 'Seguir');
    expect(find.text('Falta la historia: grábala, escríbela o sube un audio.'), findsOneWidget);
    expect(find.text('Ponle un título.'), findsOneWidget);

    await _pulsar(tester, 'Escribir');
    await tester.enterText(find.byType(TextField).at(0), 'Aquel invierno se heló la fuente.');
    await tester.enterText(find.byType(TextField).at(1), 'La noche que se heló la fuente');
    await _pulsar(tester, 'Seguir');

    expect(find.text('¿Quién la cuenta?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Carmen Ruiz');
    await tester.enterText(find.byType(TextField).at(1), 'abuela');
    await _pulsar(tester, 'Ya ha fallecido');
    await _pulsar(tester, 'Seguir');

    expect(find.text('Quien cuenta la historia decide si se publica y cómo se puede usar.'), findsOneWidget);
    expect(find.text('El permiso lo da la familia'), findsOneWidget);
    expect(find.text('Su familia me ha dado permiso para publicarla'), findsOneWidget);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Marca la casilla para confirmar el permiso.'), findsOneWidget);
    expect(llamadas.peticiones, isEmpty);

    await _pulsar(tester, 'Su familia me ha dado permiso para publicarla');
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Gracias. Tu historia está guardada.'), findsOneWidget);
    expect(find.text('En revisión'), findsWidgets);

    final alta = llamadas.peticiones.single;
    final cuerpo = jsonDecode(alta.body) as Map<String, dynamic>;
    expect(alta.method, 'PUT');
    expect(alta.url.path, matches(RegExp(r'^/api/v1/stories/[0-9a-f-]{36}$')));
    expect(cuerpo['title'], 'La noche que se heló la fuente');
    expect(cuerpo['body'], 'Aquel invierno se heló la fuente.');
    expect(cuerpo['symbol'], 'tren');
    expect(cuerpo.containsKey('category'), isFalse);
    expect(cuerpo['decade_approx'], 1950);
    expect(cuerpo['narrator_name'], 'Carmen Ruiz');
    expect(cuerpo['narrator_deceased'], isTrue);
    expect((cuerpo['place'] as Map)['name'], 'La fuente');
    expect(await Borrador.cargar(), isNull);

    await _pulsar(tester, 'Ver lo que he dejado');
    expect(llamadas.verLoHecho, 1);
  });

  testWidgets('cada paso se guarda en el borrador del dispositivo', (tester) async {
    await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'El lavadero');
    await tester.pump(const Duration(milliseconds: 400));
    final borrador = await Borrador.cargar();
    expect(borrador!.sitio, 'El lavadero');
    expect(borrador.lat, isNotNull);
  });

  testWidgets('al arrastrar, el punto guardado es el centro del mapa', (tester) async {
    await _asistente(tester);
    await _marcarSitio(tester);
    LatLng centro() => tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!.camera.center;
    final antes = centro();

    await tester.drag(find.byType(FlutterMap), const Offset(80, 60));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));

    final borrador = await Borrador.cargar();
    expect(centro(), isNot(antes));
    expect(borrador!.lat, closeTo(centro().latitude, 1e-9));
    expect(borrador.lng, closeTo(centro().longitude, 1e-9));
  });

  testWidgets('desde demasiado lejos no deja seguir', (tester) async {
    await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('Alejar'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Sitio marcado'), findsNothing);

    await _aLaHistoria(tester);
    expect(find.text('Acerca el mapa hasta ver la calle.'), findsOneWidget);
    expect(find.text('¿Dónde pasó?'), findsOneWidget);
  });

  testWidgets('Siguiente con el mapa aún deslizando guarda lo que hay bajo el pin', (tester) async {
    await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await tester.pumpAndSettle();
    final mapa = tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;

    await tester.fling(find.byType(FlutterMap), const Offset(120, 0), 2000);
    final alSoltar = mapa.camera.center;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final alPulsar = mapa.camera.center;
    expect(alPulsar, isNot(alSoltar));

    await tester.tap(find.text('Seguir').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));

    final borrador = await Borrador.cargar();
    expect(borrador!.lat, closeTo(alPulsar.latitude, 1e-8));
    expect(borrador.lng, closeTo(alPulsar.longitude, 1e-8));
  });

  testWidgets('tras acercar con un solo dedo el sitio queda marcado', (tester) async {
    await _asistente(tester);
    await _marcarSitio(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('Alejar'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Sitio marcado'), findsNothing);

    final centro = tester.getCenter(find.byType(FlutterMap));
    final primero = await tester.startGesture(centro);
    await primero.up();
    await tester.pump(const Duration(milliseconds: 50));
    final dedo = await tester.startGesture(centro);
    for (var i = 0; i < 6; i++) {
      await dedo.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await dedo.up();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Sitio marcado'), findsOneWidget);
  });

  testWidgets('elegir un pueblo en el buscador pide acercar más', (tester) async {
    await _asistente(tester);
    final buscador = tester.widget<BuscadorLugares>(find.byType(BuscadorLugares));

    buscador.onLugar(PlaceHit(label: 'Ayllón', latitude: 41.4, longitude: -3.37, kind: 'village'));
    await tester.pumpAndSettle();
    expect(find.text('Sitio marcado'), findsNothing);

    buscador.onLugar(PlaceHit(label: 'Calle Real', latitude: 41.4, longitude: -3.37, kind: 'residential'));
    await tester.pumpAndSettle();
    expect(find.text('Sitio marcado'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('con solo el sitio apuntado, empezar en otro no pregunta', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    final soloSitio = Borrador()
      ..sitio = 'La fuente'
      ..lat = 40.2
      ..lng = -3.7;
    await _asistente(tester, borrador: soloSitio, clave: clave);

    await clave.currentState!.empezarEn(const LatLng(41, -4), 'El lavadero');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Tienes una historia a medias'), findsNothing);
    final borrador = (await Borrador.cargar())!;
    expect([borrador.sitio, borrador.lat, borrador.lng], ['El lavadero', 41, -4]);
  });

  testWidgets('empezarEn guarda el punto exacto', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    await _asistente(tester, clave: clave);
    await clave.currentState!.empezarEn(const LatLng(40.3, -3.6), 'El lavadero');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));

    final borrador = await Borrador.cargar();
    expect([borrador!.lat, borrador.lng], [40.3, -3.6]);
  });

  testWidgets('el paso del sitio no desborda en un móvil pequeño con la letra al doble', (tester) async {
    await _asistente(tester);
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Atrás vuelve al paso anterior y en el primero pregunta antes de salir', (tester) async {
    final llamadas = await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await _aLaHistoria(tester);
    expect(find.text('Cuéntala'), findsOneWidget);

    for (final antes in ['¿Cuándo pasó?', '¿Qué cosa la recuerda?']) {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(antes), findsOneWidget);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('¿Dónde pasó?'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('¿Salir sin guardar?'), findsOneWidget);
    await _pulsar(tester, 'Seguir contando');
    expect(llamadas.salidas, 0);

    await _pulsar(tester, 'Salir');
    await _pulsar(tester, 'Salir y borrar lo que llevo');
    expect(llamadas.salidas, 1);
    expect(await Borrador.cargar(), isNull);
  });

  testWidgets('sin sesión, al guardar pide entrar sin perder lo contado', (tester) async {
    final llamadas = await _asistente(tester, conCuenta: false);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await _aLaHistoria(tester);
    await _pulsar(tester, 'Escribir');
    await tester.enterText(find.byType(TextField).at(0), 'Texto');
    await tester.enterText(find.byType(TextField).at(1), 'Título');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Quien la cuenta');
    await _pulsar(tester, 'Quien la cuenta me ha dado permiso para publicarla');
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Para dejar historias y ver en qué estado están.'), findsOneWidget);
    expect(llamadas.peticiones, isEmpty);
    await _pulsar(tester, 'Volver');
    expect(find.text('Quien cuenta la historia decide si se publica y cómo se puede usar.'), findsOneWidget);
  });

  testWidgets('si se vuelve atrás a mitad de grabar, lo grabado se termina y se guarda', (tester) async {
    final dir = Directory.systemTemp.createTempSync('voces-grabar');
    addTearDown(() => dir.deleteSync(recursive: true));
    final micro = _MicroFalso(dir);
    final antes = RecordPlatform.instance;
    RecordPlatform.instance = micro;
    addTearDown(() => RecordPlatform.instance = antes);
    const canal = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));

    await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await _aLaHistoria(tester);
    await tester.tap(find.bySemanticsLabel('Empezar a grabar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Grabando'), findsOneWidget);

    await tester.binding.handlePopRoute();
    // Parar y leer el archivo es E/S de verdad: se le deja tiempo real.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('¿Cuándo pasó?'), findsOneWidget);
    expect(micro.paradas, 1);

    await _pulsar(tester, 'Seguir');
    expect(find.text('Grabación terminada'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    final borrador = await Borrador.cargar();
    expect(borrador!.audioRuta, micro.ruta);
  });

  testWidgets('sin cosa no deja seguir; elegirla se guarda y se anuncia', (tester) async {
    final semantica = tester.ensureSemantics();
    await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await _pulsar(tester, 'Seguir');
    for (final cosa in Cosa.todas) {
      expect(find.text(cosa.nombre), findsOneWidget);
    }
    await _pulsar(tester, 'Seguir');
    expect(find.text('Elige una cosa.'), findsOneWidget);
    await _pulsar(tester, 'Barco');
    expect(find.text('Elige una cosa.'), findsNothing);
    expect(tester.getSemantics(find.text('Barco')), isSemantics(isSelected: true, isButton: true));
    await tester.pump(const Duration(milliseconds: 400));
    expect((await Borrador.cargar())!.cosa, 'barco');
    semantica.dispose();
  });

  testWidgets('cuándo pasó: década, año escrito o no me acuerdo', (tester) async {
    await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Pan');
    await _pulsar(tester, 'Seguir');
    bool elegida(String t) => tester.widget<PlacaPulsable>(find.widgetWithText(PlacaPulsable, t)).seleccionado!;
    expect(elegida('No me acuerdo'), isTrue);
    await tester.enterText(find.byType(TextField), '1968');
    await tester.pumpAndSettle();
    expect(elegida('Años 60'), isTrue);
    expect(elegida('No me acuerdo'), isFalse);
    await tester.enterText(find.byType(TextField), 'hace mucho');
    await tester.pumpAndSettle();
    expect(find.textContaining('No entendemos esa fecha'), findsOneWidget);
    await _pulsar(tester, 'No me acuerdo');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  testWidgets('si pasa el filtro se publica sola y lo dice', (tester) async {
    final llamadas = await _asistente(tester, estado: 'published');
    AvisosPush.instancia = AvisosPush(api: llamadas.api, canal: CanalFalso());
    addTearDown(() => AvisosPush.instancia = null);
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Gracias. Tu historia está guardada.'), findsOneWidget);
    expect(find.text('Ya está en el mapa. Cualquiera puede verla y escucharla.'), findsOneWidget);
    expect(find.text('Publicada'), findsOneWidget);
    expect(find.text('¿Te avisamos cuando se publique?'), findsNothing);
  });

  testWidgets('si el filtro no la deja pasar, dice por qué y lleva a corregirla', (tester) async {
    await _asistente(
      tester,
      responder: (request) => http.Response(
        jsonEncode({'detail': 'La historia no se entiende. Revisa el texto antes de guardarla.'}),
        422,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('No se ha podido guardar'), findsOneWidget);
    expect(find.text('La historia no se entiende. Revisa el texto antes de guardarla.'), findsOneWidget);
    await _pulsar(tester, 'Corregir la historia');
    expect(find.text('Cuéntala'), findsOneWidget);
  });

  testWidgets('si se queda en revisión, dice que la mirará alguien', (tester) async {
    await _asistente(tester);
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(
      find.text(
        'Antes de publicarla la mirará una persona del equipo. Mientras tanto, puedes corregirla desde tu cuenta.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('si se queda en revisión pregunta si avisar, y al decir que sí apunta el móvil', (tester) async {
    final llamadas = await _asistente(tester);
    AvisosPush.instancia = AvisosPush(api: llamadas.api, canal: CanalFalso());
    addTearDown(() => AvisosPush.instancia = null);
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('¿Te avisamos cuando se publique?'), findsOneWidget);
    expect(find.text('Te llegará un aviso a este móvil cuando esté en el mapa, o si no se publica.'), findsOneWidget);

    await _pulsar(tester, 'Sí, avísame');
    expect(llamadas.peticiones.map((r) => '${r.method} ${r.url.path}'), contains('PUT /api/v1/push/devices'));
    expect(find.text('¿Te avisamos cuando se publique?'), findsNothing);
    expect(find.text('Listo. Te avisaremos en este móvil.'), findsOneWidget);
  });

  testWidgets('sin app de avisos explica qué hace falta', (tester) async {
    final llamadas = await _asistente(tester);
    AvisosPush.instancia = AvisosPush(
      api: llamadas.api,
      canal: CanalFalso(resultado: ResultadoAvisos.sinDistribuidor),
    );
    addTearDown(() => AvisosPush.instancia = null);
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    await _pulsar(tester, 'Sí, avísame');
    expect(find.text('Falta una app de avisos'), findsOneWidget);
    await _pulsar(tester, 'Entendido');
    expect(find.text('¿Te avisamos cuando se publique?'), findsOneWidget);
  });

  testWidgets('una historia a medias vuelve entera, y sigue entera en el móvil', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    final aMedias = Borrador()
      ..sitio = 'La fuente'
      ..lat = 40.2
      ..lng = -3.7
      ..modo = 'escribir'
      ..titulo = 'La noche que se heló'
      ..texto = 'Aquel invierno se heló la fuente.'
      ..epoca = 'Años 50'
      ..narrador = 'Carmen'
      ..parentesco = 'abuela'
      ..cosa = 'pan'
      ..paso = 4;
    await _asistente(tester, borrador: aMedias, clave: clave);
    expect(find.text('La noche que se heló'), findsOneWidget);
    expect(find.text('Aquel invierno se heló la fuente.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    final guardado = (await Borrador.cargar())!;
    expect(guardado.id, aMedias.id);
    expect(
      [guardado.sitio, guardado.titulo, guardado.texto, guardado.epoca, guardado.narrador, guardado.parentesco],
      ['La fuente', 'La noche que se heló', 'Aquel invierno se heló la fuente.', 'Años 50', 'Carmen', 'abuela'],
    );
  });

  testWidgets('contar otra desde el mapa tras guardar no toca la anterior', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    final llamadas = await _asistente(tester, clave: clave);
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Gracias. Tu historia está guardada.'), findsOneWidget);
    final primera = llamadas.peticiones.single.url.path;

    await clave.currentState!.empezarEn(const LatLng(40.3, -3.6), 'El lavadero');
    await tester.pumpAndSettle();
    expect(find.text('El lavadero'), findsOneWidget);
    await _aLaHistoria(tester);
    expect(find.text('La noche que se heló la fuente'), findsNothing);
    await _pulsar(tester, 'Escribir');
    await tester.enterText(find.byType(TextField).at(0), 'Allí se lavaba.');
    await tester.enterText(find.byType(TextField).at(1), 'El lavadero viejo');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Seguir');
    await _pulsar(tester, 'Quien la cuenta');
    await _pulsar(tester, 'Quien la cuenta me ha dado permiso para publicarla');
    await _pulsar(tester, 'Guardar la historia');
    expect(llamadas.peticiones, hasLength(2));
    expect(llamadas.peticiones.last.method, 'PUT');
    expect(llamadas.peticiones.last.url.path, isNot(primera));
  });

  testWidgets('empezar en otro sitio con una a medias pregunta y no la mueve', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    final aMedias = Borrador()
      ..sitio = 'La fuente'
      ..lat = 40.2
      ..lng = -3.7
      ..titulo = 'La helada';
    await _asistente(tester, borrador: aMedias, clave: clave);
    clave.currentState!.empezarEn(const LatLng(41, -4), 'El lavadero').ignore();
    await tester.pumpAndSettle();
    expect(find.text('Tienes una historia a medias'), findsOneWidget);
    await _pulsar(tester, 'Seguir con la que tenía');
    await tester.pump(const Duration(milliseconds: 400));
    final guardado = (await Borrador.cargar())!;
    expect([guardado.id, guardado.sitio, guardado.lat], [aMedias.id, 'La fuente', 40.2]);
  });

  testWidgets('si se pierde la respuesta, volver a guardar repite la misma historia', (tester) async {
    var veces = 0;
    final llamadas = await _asistente(
      tester,
      responder: (_) => ++veces == 1 ? throw http.ClientException('Sin respuesta del servidor') : null,
    );
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Gracias. Tu historia está guardada.'), findsNothing);
    await _pulsar(tester, 'Volver a intentarlo');
    expect(find.text('Gracias. Tu historia está guardada.'), findsOneWidget);
    expect(llamadas.peticiones.map((p) => p.url.path).toSet(), hasLength(1));
    expect(llamadas.peticiones.last.body, llamadas.peticiones.first.body);
  });

  testWidgets('dejarlo para luego sale y conserva la historia', (tester) async {
    final llamadas = await _asistente(tester);
    await _marcarSitio(tester);
    await tester.enterText(find.byType(TextField).last, 'La fuente');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _pulsar(tester, 'Guardar y seguir luego');
    expect(llamadas.salidas, 1);
    expect((await Borrador.cargar())!.sitio, 'La fuente');
  });

  testWidgets('mientras se envía no se puede salir ni borrar', (tester) async {
    final espera = Completer<http.Response?>();
    final llamadas = await _asistente(tester, responder: (_) => espera.future);
    await _rellenar(tester);
    await tester.ensureVisible(find.text('Guardar la historia'));
    await tester.tap(find.text('Guardar la historia'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(llamadas.peticiones, hasLength(1));

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Salir y borrar lo que llevo'), findsNothing);
    expect(llamadas.salidas, 0);

    espera.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Gracias. Tu historia está guardada.'), findsOneWidget);
  });

  testWidgets('si ya se publicó la primera versión, lo corregido después no se pierde', (tester) async {
    await _asistente(
      tester,
      responder: (_) => http.Response(
        jsonEncode({
          'id': 'nueva',
          'number': 197,
          'title': 'El título de antes',
          'body': 'El texto de antes.',
          'license': 'CC-BY-SA-4.0',
          'status': 'published',
          'category': 'otro',
          'place': {'id': 'p', 'name': 'La fuente', 'latitude': 40.2, 'longitude': -3.7},
          'media': [],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await _rellenar(tester);
    await _pulsar(tester, 'Guardar la historia');
    expect(find.text('Gracias. Tu historia está guardada.'), findsNothing);
    expect(find.textContaining('ya se publicó con lo que mandaste'), findsOneWidget);
    expect((await Borrador.cargar())!.titulo, 'La noche que se heló la fuente');
  });

  testWidgets('contar otra en un sitio con zona sigue siendo zona', (tester) async {
    final clave = GlobalKey<ContarPageState>();
    await _asistente(tester, clave: clave);
    clave.currentState!.empezarEn(const LatLng(40.35, -3.61), 'El barrio', aproximado: true).ignore();
    await tester.pumpAndSettle();
    expect(tester.widget<Casilla>(find.widgetWithText(Casilla, 'Mostrar solo la zona')).marcada, isTrue);
    expect(find.byType(CircleLayer), findsOneWidget);
  });

  testWidgets('al borrar la cuenta no queda nada de lo que se estaba contando', (tester) async {
    await _asistente(
      tester,
      borrador: Borrador(lat: 40.3, lng: -3.6, sitio: 'El lavadero', titulo: 'La riada'),
    );
    expect(find.text('El lavadero'), findsOneWidget);
    Borrador.olvidar().ignore();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('El lavadero'), findsNothing);
    expect(await Borrador.cargar(), isNull);
  });
}
