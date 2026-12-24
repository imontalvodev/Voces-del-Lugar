import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voces/api.dart';
import 'package:voces/links.dart';
import 'package:voces/pages/persona_page.dart';
import 'package:voces/pages/story_page.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/ficha.dart';

const _id = '3f2b8c1e-9a4d-4e7b-b1c2-5d6e7f8a9b0c';

Map<String, dynamic> _historia(int i, {String lugar = 'p1', double latitud = 41.8}) => {
  'id': 's$i',
  'title': 'Historia $i',
  'license': 'CC-BY-SA-4.0',
  'status': 'published',
  'category': 'anecdota',
  'author_id': 'u9',
  'place': {'id': lugar, 'name': 'Sitio $lugar', 'latitude': latitud, 'longitude': -2.4},
  'media': <Object>[],
};

Map<String, dynamic> _persona({
  String nombre = 'Carmen Ruiz',
  String? parentesco = 'abuela',
  bool fallecido = true,
  List<Map<String, dynamic>>? historias,
}) => {
  'id': _id,
  'name': nombre,
  'relation': parentesco,
  'deceased': fallecido,
  'stories': historias ?? [_historia(1), _historia(2, lugar: 'p2', latitud: 41.81)],
};

VocesApi _api(List<http.Request> llamadas, Map<String, dynamic> persona, List<int> fallos) => VocesApi(
  client: MockClient((request) async {
    llamadas.add(request);
    final path = request.url.path;
    if (path.startsWith('/api/v1/people/')) {
      if (fallos.isNotEmpty) return http.Response('{}', fallos.removeAt(0));
      return http.Response(jsonEncode(persona), 200);
    }
    if (path.startsWith('/api/v1/stories/')) {
      final historias = (persona['stories'] as List).cast<Map<String, dynamic>>();
      return http.Response(jsonEncode(historias.firstWhere((h) => path.endsWith('/${h['id']}'))), 200);
    }
    return http.Response('[]', 200);
  }),
);

Future<List<http.Request>> _pagina(
  WidgetTester tester, {
  Map<String, dynamic>? json,
  List<int> fallos = const [],
  Size pantalla = const Size(412, 2400),
}) async {
  tester.view.physicalSize = pantalla;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = <http.Request>[];
  await tester.pumpWidget(
    ApiScope(
      api: _api(llamadas, json ?? _persona(), [...fallos]),
      child: MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        home: const PersonaPage(id: _id, conTeselas: false),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return llamadas;
}

Future<void> _pulsar(WidgetTester tester, Finder donde) async {
  await tester.ensureVisible(donde);
  await tester.pumpAndSettle();
  await tester.tap(donde);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la cabecera dice quién es y debajo van sus historias', (tester) async {
    final llamadas = await _pagina(tester);
    expect(llamadas.single.url.path, '/api/v1/people/$_id');
    expect(find.text('Carmen Ruiz'), findsOneWidget);
    expect(find.text('abuela'), findsOneWidget);
    expect(find.text('Ya ha fallecido'), findsOneWidget);
    expect(find.text('2 historias'), findsOneWidget);
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(find.text('Historia 1'), findsOneWidget);
    expect(find.text('Historia 2'), findsOneWidget);
  });

  testWidgets('con una sola va en singular y no inventa lo que falta', (tester) async {
    await _pagina(tester, json: _persona(parentesco: null, fallecido: false, historias: [_historia(1)]));
    expect(find.text('1 historia'), findsOneWidget);
    expect(find.text('abuela'), findsNothing);
    expect(find.text('Ya ha fallecido'), findsNothing);
  });

  testWidgets('si no existe lo dice', (tester) async {
    await _pagina(tester, fallos: [404]);
    expect(find.text('No está esa persona.'), findsOneWidget);
    expect(find.text('Volver a intentarlo'), findsNothing);
    expect(find.text('Compartir'), findsNothing);
  });

  testWidgets('con otro error deja reintentar y entonces carga', (tester) async {
    final llamadas = await _pagina(tester, fallos: [500]);
    expect(find.text('No está esa persona.'), findsNothing);
    expect(find.text('Carmen Ruiz'), findsNothing);
    await _pulsar(tester, find.text('Volver a intentarlo'));
    expect(llamadas, hasLength(2));
    expect(find.text('Carmen Ruiz'), findsOneWidget);
    expect(find.text('Volver a intentarlo'), findsNothing);
  });

  testWidgets('tocar una historia la abre', (tester) async {
    await _pagina(tester);
    await _pulsar(tester, find.text('Historia 2'));
    expect(find.byType(StoryPage), findsOneWidget);
    expect(tester.widget<StoryPage>(find.byType(StoryPage)).story.id, 's2');
    // El fondo del mapa no se puede dibujar en las pruebas.
    expect(tester.takeException(), isUnsupportedError);
  });

  testWidgets('la dirección /persona/<id> abre su página', (tester) async {
    expect(personaPath(_id), '/persona/$_id');
    expect(personaIdFromPath('/persona/$_id'), _id);
    expect(personaIdFromPath('/persona/'), isNull);
    expect(personaIdFromPath('/persona/$_id/otra'), isNull);

    final llamadas = <http.Request>[];
    await tester.pumpWidget(
      ApiScope(
        // Sin historias no hay mapa: la ruta pide las teselas de verdad.
        api: _api(llamadas, _persona(historias: []), []),
        child: MaterialApp(
          theme: vdlTheme(VdlColors.claro, Brightness.light),
          onGenerateRoute: vocesRoute,
          home: const SizedBox(),
        ),
      ),
    );
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/persona/$_id');
    await tester.pumpAndSettle();
    expect(tester.widget<PersonaPage>(find.byType(PersonaPage)).id, _id);
    expect(llamadas.single.url.path, '/api/v1/people/$_id');
  });

  testWidgets('el mapa pone una chincheta por sitio, no por historia', (tester) async {
    await _pagina(
      tester,
      json: _persona(historias: [_historia(1), _historia(2), _historia(3, lugar: 'p2', latitud: 41.81)]),
    );
    expect(find.byType(FichaHistoria), findsNWidgets(3));
    expect(find.byType(Chincheta), findsNWidgets(2));
  });

  testWidgets('no desborda a 320 px con la letra al doble', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pagina(
      tester,
      json: _persona(nombre: 'María de los Ángeles Fernández de la Fuente', parentesco: 'bisabuela por parte de madre'),
      pantalla: const Size(320, 4000),
    );
    expect(find.byType(FichaHistoria), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
