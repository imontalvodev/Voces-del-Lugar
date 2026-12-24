import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/borrador.dart';
import 'package:voces/pages/contar_page.dart';
import 'package:voces/permisos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

const _ids = ['00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002'];

http.Response _json(Object cuerpo, [int estado = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(cuerpo)), estado, headers: {'content-type': 'application/json'});

http.Response _historia([Iterable<String> fotos = const []]) => _json({
  'id': 'nueva',
  'number': 197,
  'title': 'La noche',
  'license': 'CC-BY-SA-4.0',
  'status': 'pending_review',
  'category': 'otro',
  'place': {'id': 'p', 'name': 'La fuente', 'latitude': 40.2, 'longitude': -3.7},
  'media': [
    for (final id in fotos) {'id': id, 'media_type': 'photo', 'url': '/media/$id'},
  ],
}, 201);

void main() {
  late Directory carpeta;
  late List<http.Request> peticiones;
  // Las que tiene el servidor de mentira.
  late Set<String> subidas;

  setUp(() {
    carpeta = Directory.systemTemp.createTempSync('contar');
    Directory('${carpeta.path}/fotos').createSync();
    peticiones = [];
    subidas = {};
  });
  tearDown(() => carpeta.deleteSync(recursive: true));

  String ruta(String id) => '${carpeta.path}/fotos/$id.jpg';

  // Los ficheros son de verdad: hay que salir del reloj de mentira.
  Future<void> asentar(WidgetTester tester) async {
    // Cada paso con un fichero (abrir, leer, cerrar) necesita su vuelta.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pulsar(WidgetTester tester, Finder donde) async {
    await tester.ensureVisible(donde);
    await asentar(tester);
    await tester.tap(donde);
    await asentar(tester);
  }

  Borrador borrador({int paso = 4, bool conFotos = true}) {
    if (conFotos) {
      for (final id in _ids) {
        File(ruta(id)).writeAsBytesSync(_png);
      }
    }
    return Borrador(
      paso: paso,
      lat: 40.2,
      lng: -3.7,
      sitio: 'La fuente',
      titulo: 'La noche',
      texto: 'Se heló la fuente.',
      modo: 'escribir',
      tipo: 'otro',
      permisoDe: 'narrator',
      permiso: true,
      fotos: [
        if (conFotos)
          for (final id in _ids) (id: id, ruta: ruta(id)),
      ],
    );
  }

  Future<void> montar(
    WidgetTester tester,
    Borrador b, {
    FutureOr<http.Response?> Function(http.Request request)? responder,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await b.guardar();
    tester.view.physicalSize = const Size(412, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = VocesApi(
      client: MockClient((request) async {
        peticiones.add(request);
        final propia = await responder?.call(request);
        if (propia != null) return propia;
        if (request.url.path.endsWith('/people/known')) return _json(<Object>[]);
        final id = request.url.pathSegments.last;
        if (request.url.path.contains('/photos/')) subidas.add(id);
        if (request.method == 'DELETE') {
          return http.Response('', subidas.remove(id) ? 204 : 404);
        }
        return _historia(subidas);
      }),
    );
    api.account = Account(token: 't', id: 'u1', displayName: 'Ana', role: 'contributor', email: 'a@b.c');
    await tester.pumpWidget(
      ApiScope(
        api: api,
        child: MaterialApp(
          theme: vdlTheme(VdlColors.claro, Brightness.light),
          home: ContarPage(
            api: api,
            conTeselas: false,
            permisoMicro: () async => EstadoPermiso.concedido,
            onSalir: () {},
            onVerLoHecho: () {},
          ),
        ),
      ),
    );
    await asentar(tester);
  }

  List<String> fotosEnviadas() => [
    for (final p in peticiones)
      if (p.url.path.contains('/photos/')) p.url.pathSegments.last,
  ];

  testWidgets('las fotos se suben después de la historia y luego se borran', (tester) async {
    await montar(tester, borrador());
    await pulsar(tester, find.text('Guardar la historia'));

    expect(peticiones.first.url.path, isNot(contains('/photos/')));
    expect(fotosEnviadas(), _ids);
    expect(_ids.where((id) => File(ruta(id)).existsSync()), isEmpty);
    expect(await Borrador.cargar(), isNull);
  });

  testWidgets('si falla la segunda, el reintento manda solo la que falta con la misma historia', (tester) async {
    var fallar = true;
    await montar(
      tester,
      borrador(),
      responder: (r) {
        if (fallar && r.url.path.endsWith(_ids[1])) {
          fallar = false;
          return _json({'detail': 'Ahora no'}, 500);
        }
        return null;
      },
    );
    await pulsar(tester, find.text('Guardar la historia'));
    expect(_ids.every((id) => File(ruta(id)).existsSync()), isTrue);

    await pulsar(tester, find.text('Volver a intentarlo'));

    expect(fotosEnviadas(), [_ids[0], _ids[1], _ids[1]]);
    final historias = peticiones.where((p) => !p.url.path.contains('/photos/')).map((p) => p.url.path);
    expect(historias, hasLength(2));
    expect(historias.toSet(), hasLength(1));
  });

  testWidgets('una foto ya subida que se quita se borra del servidor', (tester) async {
    var fallar = true;
    await montar(
      tester,
      borrador(),
      responder: (r) {
        if (fallar && r.url.path.endsWith(_ids[1])) {
          fallar = false;
          return _json({'detail': 'No se admite.'}, 422);
        }
        return null;
      },
    );
    await pulsar(tester, find.text('Guardar la historia'));
    await pulsar(tester, find.text('Corregir la historia'));
    await pulsar(tester, find.bySemanticsLabel('Quitar la foto 1'));
    await pulsar(tester, find.text('Siguiente: quién la cuenta'));
    await pulsar(tester, find.text('Siguiente: permiso'));
    await pulsar(tester, find.text('Guardar la historia'));

    expect(
      [
        for (final p in peticiones)
          if (p.method == 'DELETE') p.url.path,
      ],
      ['/api/v1/media/${_ids[0]}'],
    );
    expect(fotosEnviadas(), [_ids[0], _ids[1], _ids[1]]);
  });

  testWidgets('un 422 dice qué foto es', (tester) async {
    await montar(
      tester,
      borrador(),
      responder: (r) => r.url.path.endsWith(_ids[1]) ? _json({'detail': 'No se admite.'}, 422) : null,
    );
    await pulsar(tester, find.text('Guardar la historia'));

    expect(find.textContaining('Foto 2: No se admite.'), findsOneWidget);
    expect(await tester.runAsync(Borrador.cargar), isNotNull);
  });

  testWidgets('elegir una persona conocida rellena nombre, parentesco y fallecido', (tester) async {
    await montar(
      tester,
      borrador(paso: 3, conFotos: false),
      responder: (r) => r.url.path.endsWith('/people/known')
          ? _json([
              {'id': 'x', 'name': 'María', 'relation': 'Mi abuela', 'deceased': true, 'stories': 2},
            ])
          : null,
    );
    await pulsar(tester, find.text('María · Mi abuela'));

    expect(find.widgetWithText(TextField, 'María'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Mi abuela'), findsOneWidget);
    final guardado = await Borrador.cargar();
    expect(guardado!.fallecido, isTrue);
    expect(guardado.permisoDe, 'family');
  });

  testWidgets('si falla la lista de personas no se enseña nada ni bloquea', (tester) async {
    await montar(
      tester,
      borrador(paso: 3, conFotos: false),
      responder: (r) => r.url.path.endsWith('/people/known') ? _json({'detail': 'roto'}, 500) : null,
    );

    expect(find.text('Otra historia de'), findsNothing);
    await pulsar(tester, find.text('Siguiente: permiso'));
    expect(find.text('Guardar la historia'), findsOneWidget);
  });

  testWidgets('el borrador conserva las fotos', (tester) async {
    await montar(tester, borrador(paso: 2));

    expect(find.byType(Image), findsNWidgets(2));
    expect((await Borrador.cargar())!.fotos.map((f) => f.id), _ids);
  });

  testWidgets('descartar borra las fotos', (tester) async {
    await montar(tester, borrador(paso: 1));
    unawaited(Borrador.olvidar());
    await asentar(tester);

    expect(_ids.where((id) => File(ruta(id)).existsSync()), isEmpty);
  });
}
