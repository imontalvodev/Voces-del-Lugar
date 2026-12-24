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

  Borrador borrador({int paso = 6, bool conFotos = true}) {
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
      cosa: 'pan',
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
    await pulsar(tester, find.text('Seguir'));
    await pulsar(tester, find.text('Seguir'));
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

  Map<String, dynamic> publicada(Map<String, dynamic> enviado, {String estado = 'published', String? motivo}) => {
    ...enviado,
    'id': 'x',
    'status': estado,
    'review_reason': motivo,
    'author_id': 'u1',
    'place': {'id': 'p1', ...enviado['place'] as Map<String, dynamic>},
    'media': [
      for (final id in subidas) {'id': id, 'media_type': 'photo', 'url': '/api/v1/media/$id'},
    ],
  };

  testWidgets('pasar a «solo la zona» tras un fallo corrige la que ya estaba publicada', (tester) async {
    var fallar = true;
    var estado = 'published';
    late Map<String, dynamic> guardada;
    await montar(
      tester,
      borrador(),
      responder: (r) {
        final camino = r.url.path;
        if (fallar && camino.endsWith(_ids[1])) {
          fallar = false;
          return _json({'detail': 'No se admite.'}, 422);
        }
        if (camino.endsWith('/withdraw')) estado = 'pending_review';
        if (camino.endsWith('/restore')) estado = 'published';
        if (r.method == 'PUT' && !camino.contains('/photos/')) {
          // Como la API: una publicada no admite cambios.
          if (peticiones.length == 1 || estado != 'published') guardada = jsonDecode(r.body) as Map<String, dynamic>;
        }
        if (camino.contains('/photos/')) subidas.add(r.url.pathSegments.last);
        if (camino.endsWith('/known')) return null;
        return _json(publicada(guardada, estado: estado, motivo: estado == 'published' ? null : 'withdrawn'));
      },
    );
    await pulsar(tester, find.text('Guardar la historia'));
    await pulsar(tester, find.text('Corregir la historia'));
    for (var i = 0; i < 3; i++) {
      await pulsar(tester, find.text('Atrás'));
    }
    await pulsar(tester, find.text('Mostrar solo la zona'));
    for (var i = 0; i < 5; i++) {
      await pulsar(tester, find.text('Seguir'));
    }
    final antes = peticiones.length;
    await pulsar(tester, find.text('Guardar la historia'));

    final despues = [for (final p in peticiones.skip(antes)) '${p.method} ${p.url.pathSegments.last}'];
    final id = peticiones.first.url.pathSegments.last;
    expect(despues, ['PUT $id', 'POST withdraw', 'PUT $id', 'PUT ${_ids[1]}', 'POST restore']);
    expect((guardada['place'] as Map)['approximate'], isTrue);
    expect(estado, 'published');
    expect(find.textContaining('Gracias'), findsOneWidget);
  });

  testWidgets('repetir sin cambiar nada no retira la publicada', (tester) async {
    var fallar = true;
    late Map<String, dynamic> guardada;
    await montar(
      tester,
      borrador(),
      responder: (r) {
        if (fallar && r.url.path.endsWith(_ids[1])) {
          fallar = false;
          return _json({'detail': 'Ahora no'}, 500);
        }
        if (r.method == 'PUT' && !r.url.path.contains('/photos/')) {
          guardada = jsonDecode(r.body) as Map<String, dynamic>;
        }
        if (r.url.path.contains('/photos/')) subidas.add(r.url.pathSegments.last);
        return _json(publicada(guardada));
      },
    );
    await pulsar(tester, find.text('Guardar la historia'));
    await pulsar(tester, find.text('Volver a intentarlo'));
    expect(peticiones.where((p) => p.method == 'POST'), isEmpty);
    expect(find.textContaining('Gracias'), findsOneWidget);
  });

  testWidgets('perder las copias del móvil no borra las fotos ya subidas, y se avisa', (tester) async {
    subidas.addAll(_ids);
    final b = borrador()..enviada = true;
    for (final id in _ids) {
      File(ruta(id)).deleteSync();
    }
    await montar(tester, b);
    expect(find.text('Cuéntala'), findsOneWidget);
    expect(find.textContaining('2 fotos que habías elegido ya no están aquí'), findsOneWidget);
    await pulsar(tester, find.text('Seguir'));
    await pulsar(tester, find.text('Seguir'));
    await pulsar(tester, find.text('Guardar la historia'));
    expect(peticiones.where((p) => p.method == 'DELETE'), isEmpty);
    expect(find.textContaining('Gracias'), findsOneWidget);
  });

  testWidgets('si la historia ya no está, se puede guardar como nueva', (tester) async {
    final b = borrador()..enviada = true;
    await montar(
      tester,
      b,
      responder: (r) => r.url.path.endsWith(b.id) ? _json({'detail': 'Esta historia se borró'}, 410) : null,
    );
    await pulsar(tester, find.text('Guardar la historia'));
    await pulsar(tester, find.text('Guardarla como nueva'));
    final ids = [
      for (final p in peticiones)
        if (p.method == 'PUT' && !p.url.path.contains('/photos/')) p.url.pathSegments.last,
    ];
    expect(ids, hasLength(2));
    expect(ids.last, isNot(b.id));
    expect(fotosEnviadas(), hasLength(2));
    expect(fotosEnviadas().toSet().intersection(_ids.toSet()), isEmpty);
    expect(find.textContaining('Gracias'), findsOneWidget);
  });

  testWidgets('salir y borrar quita también lo que ya se había publicado', (tester) async {
    final b = borrador(paso: 1)..enviada = true;
    await montar(tester, b);
    await pulsar(tester, find.text('Salir'));
    expect(find.textContaining('también se quita del mapa'), findsOneWidget);
    await pulsar(tester, find.text('Salir y borrar lo que llevo'));
    expect(peticiones.where((p) => p.method == 'DELETE').single.url.path, '/api/v1/stories/${b.id}');
    expect(await Borrador.cargar(), isNull);
  });

  testWidgets('sin conexión no se borra a medias', (tester) async {
    final b = borrador(paso: 1)..enviada = true;
    await montar(tester, b, responder: (r) => r.method == 'DELETE' ? _json({'detail': 'roto'}, 500) : null);
    await pulsar(tester, find.text('Salir'));
    await pulsar(tester, find.text('Salir y borrar lo que llevo'));
    expect(find.textContaining('No se ha podido borrar'), findsOneWidget);
    expect((await Borrador.cargar())!.id, b.id);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('el permiso de una persona no vale para otra', (tester) async {
    await montar(tester, borrador(paso: 5, conFotos: false));
    await tester.enterText(find.byType(TextField).first, 'María');
    await asentar(tester);
    final guardado = await Borrador.cargar();
    expect(guardado!.permiso, isFalse);
    expect(guardado.permisoDe, 'narrator');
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
      borrador(paso: 5, conFotos: false),
      responder: (r) => r.url.path.endsWith('/people/known')
          ? _json([
              {'id': 'x', 'name': 'María', 'relation': 'Mi abuela', 'deceased': true, 'stories': 2},
            ])
          : null,
    );
    await pulsar(tester, find.text('María. Mi abuela'));

    expect(find.widgetWithText(TextField, 'María'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Mi abuela'), findsOneWidget);
    final guardado = await Borrador.cargar();
    expect(guardado!.fallecido, isTrue);
    expect(guardado.permisoDe, 'family');
  });

  testWidgets('si falla la lista de personas no se enseña nada ni bloquea', (tester) async {
    await montar(
      tester,
      borrador(paso: 5, conFotos: false),
      responder: (r) => r.url.path.endsWith('/people/known') ? _json({'detail': 'roto'}, 500) : null,
    );

    expect(find.text('Otra historia de'), findsNothing);
    await pulsar(tester, find.text('Seguir'));
    expect(find.text('Guardar la historia'), findsOneWidget);
  });

  testWidgets('el borrador conserva las fotos', (tester) async {
    await montar(tester, borrador(paso: 4));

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
