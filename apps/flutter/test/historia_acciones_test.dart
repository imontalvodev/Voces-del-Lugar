import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voces/api.dart';
import 'package:voces/pages/story_page.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';

Map<String, dynamic> _json({String status = 'published', String? motivo, bool approximate = false}) => {
  'id': 's1',
  'number': 142,
  'title': 'La noche que se heló la fuente',
  'body': 'Aquel invierno bajó tanto el frío.',
  'narrator_name': 'Carmen Ruiz',
  'narrator_relation': 'abuela',
  'narrator_deceased': false,
  'decade_approx': 1950,
  'license': 'CC-BY-SA-4.0',
  'status': status,
  'review_reason': motivo,
  'category': 'anecdota',
  'author_id': 'u9',
  'author_name': 'Lucía Ortega',
  'place': {'id': 'p1', 'name': 'Plaza Mayor', 'latitude': 41.8, 'longitude': -2.4, 'approximate': approximate},
  'media': [],
};

Future<List<http.Request>> _ficha(
  WidgetTester tester, {
  Map<String, dynamic>? json,
  String? rol,
  String userId = 'u1',
  String? errorAlBorrar,
  bool conAnterior = false,
}) async {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = <http.Request>[];
  var actual = json ?? _json();
  final api = VocesApi(
    client: MockClient((request) async {
      llamadas.add(request);
      final ruta = request.url.path;
      if (request.method == 'DELETE') {
        if (errorAlBorrar != null) return http.Response(jsonEncode({'detail': errorAlBorrar}), 500);
        return http.Response('', 204);
      }
      if (ruta.endsWith('/report')) return http.Response('{}', 201);
      if (ruta.endsWith('/withdraw')) {
        actual = {...actual, 'status': 'pending_review', 'review_reason': 'withdrawn'};
      }
      if (ruta.endsWith('/restore')) actual = {...actual, 'status': 'published', 'review_reason': null};
      return http.Response(jsonEncode(actual), 200);
    }),
  );
  if (rol != null) api.account = Account(token: 't', id: userId, displayName: 'Ana', role: rol, email: 'a@b.c');
  final ficha = StoryPage(story: StoryPin.fromJson(actual), conTeselas: false);
  await tester.pumpWidget(
    ApiScope(
      api: api,
      child: MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        home: conAnterior
            ? Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ficha)),
                    child: const Text('Abrir la ficha'),
                  ),
                ),
              )
            : ficha,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (conAnterior) {
    await tester.tap(find.text('Abrir la ficha'));
    await tester.pumpAndSettle();
  }
  return llamadas;
}

Future<void> _pulsar(WidgetTester tester, String texto) async {
  final donde = find.text(texto);
  await tester.ensureVisible(donde);
  await tester.pumpAndSettle();
  await tester.tap(donde);
  await tester.pumpAndSettle();
}

Iterable<http.Request> _cambios(List<http.Request> llamadas) => llamadas.where((r) => r.method != 'GET');

void main() {
  testWidgets('quien no tiene cuenta avisa de que una historia publicada ofende', (tester) async {
    final llamadas = await _ficha(tester);
    await _pulsar(tester, 'Avisar de un problema');
    expect(find.text('¿Qué pasa con esta historia?'), findsOneWidget);
    await _pulsar(tester, 'Insulta o ataca a alguien');
    await _pulsar(tester, 'Enviar');
    final envio = _cambios(llamadas).single;
    expect(envio.method, 'POST');
    expect(envio.url.path, '/api/v1/stories/s1/report');
    expect(jsonDecode(envio.body), {'reason': 'offensive'});
    expect(envio.headers.containsKey('Authorization'), isFalse);
    expect(find.text('Gracias. Lo hemos anotado.'), findsOneWidget);
  });

  testWidgets('enviar un aviso sin motivo enseña el error y no manda nada', (tester) async {
    final llamadas = await _ficha(tester);
    await _pulsar(tester, 'Avisar de un problema');
    await _pulsar(tester, 'Enviar');
    expect(find.text('Elige qué pasa antes de enviar.'), findsOneWidget);
    expect(_cambios(llamadas), isEmpty);
  });

  testWidgets('un aviso de la familia sin cuenta se explica antes y se envía si se acepta', (tester) async {
    final llamadas = await _ficha(tester);
    await _pulsar(tester, 'Avisar de un problema');
    await _pulsar(tester, 'Habla de mí o de mi familia y quiero que se quite');
    await _pulsar(tester, 'Enviar');
    expect(find.text('Antes de enviarlo'), findsOneWidget);
    expect(find.text('Con una cuenta se retira al momento. Sin ella, queda anotado para revisarlo.'), findsOneWidget);
    expect(_cambios(llamadas), isEmpty);
    await _pulsar(tester, 'Enviar');
    final envio = _cambios(llamadas).single;
    expect(envio.url.path, '/api/v1/stories/s1/report');
    expect(jsonDecode(envio.body), {'reason': 'family'});
    expect(find.text('Gracias. Lo hemos anotado.'), findsOneWidget);
  });

  testWidgets('quien la subió no ve «Avisar de un problema»', (tester) async {
    await _ficha(tester, rol: 'contributor', userId: 'u9');
    expect(find.text('Avisar de un problema'), findsNothing);
  });

  testWidgets('quien la subió la retira y la ficha ofrece volver a publicarla', (tester) async {
    final llamadas = await _ficha(tester, rol: 'contributor', userId: 'u9');
    await _pulsar(tester, 'Retirar del mapa');
    await _pulsar(tester, 'Sí, retirar del mapa');
    expect(_cambios(llamadas).single.url.path, '/api/v1/stories/s1/withdraw');
    expect(find.text('Volver a publicar'), findsOneWidget);
    expect(find.text('La has retirado. Solo la ves tú.'), findsOneWidget);
  });

  testWidgets('volver a publicar llama a /restore', (tester) async {
    final llamadas = await _ficha(
      tester,
      rol: 'contributor',
      userId: 'u9',
      json: _json(status: 'pending_review', motivo: 'withdrawn'),
    );
    await _pulsar(tester, 'Volver a publicar');
    final envio = _cambios(llamadas).single;
    expect(envio.method, 'POST');
    expect(envio.url.path, '/api/v1/stories/s1/restore');
    expect(find.text('Vuelve a estar en el mapa.'), findsOneWidget);
  });

  testWidgets('quien la subió la borra tras confirmarlo y vuelve a la pantalla anterior', (tester) async {
    final llamadas = await _ficha(tester, rol: 'contributor', userId: 'u9', conAnterior: true);
    await _pulsar(tester, 'Borrar la historia');
    expect(find.text('¿Borrar la historia?'), findsOneWidget);
    await _pulsar(tester, 'Sí, borrar la historia');
    final envio = _cambios(llamadas).single;
    expect(envio.method, 'DELETE');
    expect(envio.url.path, '/api/v1/stories/s1');
    expect(find.byType(StoryPage), findsNothing);
    expect(find.text('Abrir la ficha'), findsOneWidget);
    expect(find.text('Historia borrada.'), findsOneWidget);
  });

  testWidgets('cancelar el borrado no manda nada', (tester) async {
    final llamadas = await _ficha(tester, rol: 'contributor', userId: 'u9');
    await _pulsar(tester, 'Borrar la historia');
    await _pulsar(tester, 'Cancelar');
    expect(_cambios(llamadas), isEmpty);
    expect(find.byType(StoryPage), findsOneWidget);
  });

  testWidgets('quien modera y no la subió no puede borrarla', (tester) async {
    await _ficha(tester, rol: 'curator');
    expect(find.text('Borrar la historia'), findsNothing);
  });

  testWidgets('quien administra puede borrar la historia de otra persona', (tester) async {
    await _ficha(tester, rol: 'admin');
    expect(find.text('Borrar la historia'), findsOneWidget);
  });

  testWidgets('quien modera no ve «Publicar en el mapa» en una historia retirada', (tester) async {
    await _ficha(
      tester,
      rol: 'curator',
      json: _json(status: 'pending_review', motivo: 'withdrawn'),
    );
    expect(find.text('Publicar en el mapa'), findsNothing);
  });

  testWidgets('quien la subió ve el aviso de una historia denunciada', (tester) async {
    await _ficha(
      tester,
      rol: 'contributor',
      userId: 'u9',
      json: _json(status: 'pending_review', motivo: 'reported'),
    );
    expect(find.text('Alguien ha avisado de un problema. No se ve en el mapa mientras se revisa.'), findsOneWidget);
  });

  testWidgets('una historia aproximada dice «Zona aproximada» y pinta un círculo', (tester) async {
    await _ficha(tester, json: _json(approximate: true));
    expect(find.text('Zona aproximada'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is CircleLayer), findsOneWidget);
  });

  testWidgets('si el servidor falla al borrar, la ficha sigue abierta y enseña el mensaje', (tester) async {
    final llamadas = await _ficha(
      tester,
      rol: 'contributor',
      userId: 'u9',
      conAnterior: true,
      errorAlBorrar: 'No se ha podido borrar.',
    );
    await _pulsar(tester, 'Borrar la historia');
    await _pulsar(tester, 'Sí, borrar la historia');
    expect(_cambios(llamadas).single.method, 'DELETE');
    expect(find.byType(StoryPage), findsOneWidget);
    expect(find.text('No se ha podido borrar.'), findsOneWidget);
    expect(find.text('Historia borrada.'), findsNothing);
  });
}
