import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voces/api.dart';
import 'package:voces/pages/persona_page.dart';
import 'package:voces/pages/story_page.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/galeria.dart';
import 'package:voces/ui/reproductor.dart';

const _foto = {'id': 'f1', 'media_type': 'photo', 'url': '/api/v1/media/f1'};

Map<String, dynamic> _json({
  List<Map<String, dynamic>> media = const [],
  String? persona,
  String? nombre = 'Carmen Ruiz',
}) => {
  'id': 's1',
  'number': 142,
  'title': 'La noche que se heló la fuente',
  'body': 'Aquel invierno bajó tanto el frío.',
  'narrator_name': nombre,
  'narrator_relation': 'abuela',
  'narrator_deceased': false,
  'person_id': persona,
  'decade_approx': 1950,
  'license': 'CC-BY-SA-4.0',
  'status': 'published',
  'category': 'anecdota',
  'author_id': 'u9',
  'author_name': 'Lucía Ortega',
  'place': {'id': 'p1', 'name': 'Plaza Mayor', 'latitude': 41.8, 'longitude': -2.4, 'approximate': false},
  'media': media,
};

Future<List<http.Request>> _ficha(
  WidgetTester tester, {
  Map<String, dynamic>? json,
  String? userId,
  Size pantalla = const Size(412, 2400),
}) async {
  tester.view.physicalSize = pantalla;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = <http.Request>[];
  var actual = json ?? _json();
  final api = VocesApi(
    client: MockClient((request) async {
      llamadas.add(request);
      if (request.method == 'DELETE') {
        actual = {...actual, 'media': <Map<String, dynamic>>[]};
        return http.Response('', 204);
      }
      if (request.url.path.startsWith('/api/v1/people/')) return http.Response('{}', 404);
      return http.Response(jsonEncode(actual), 200);
    }),
  );
  if (userId != null) {
    api.account = Account(token: 't', id: userId, displayName: 'Ana', role: 'contributor', email: 'a@b.c');
  }
  await tester.pumpWidget(
    ApiScope(
      api: api,
      child: MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        home: StoryPage(story: StoryPin.fromJson(actual)),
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
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('las fotos van entre el reproductor y el texto', (tester) async {
    const audio = {'id': 'a1', 'media_type': 'audio', 'url': '/api/v1/media/a1'};
    await _ficha(tester, json: _json(media: [audio, _foto]));
    final galeria = tester.getRect(find.byType(Galeria));
    expect(galeria.top, greaterThanOrEqualTo(tester.getRect(find.byType(Reproductor)).bottom));
    expect(galeria.bottom, lessThanOrEqualTo(tester.getRect(find.text('Lo que cuenta')).top));
  });

  testWidgets('sin fotos no se añade nada', (tester) async {
    await _ficha(tester);
    expect(find.byType(Galeria), findsNothing);
  });

  testWidgets('quien visita no puede quitar la foto', (tester) async {
    await _ficha(tester, json: _json(media: [_foto]));
    await _pulsar(tester, find.byKey(const ValueKey('foto-f1')));
    expect(find.byTooltip('Cerrar'), findsOneWidget);
    expect(find.text('Quitar foto'), findsNothing);
  });

  testWidgets('en el visor se pasa de foto con botones y teclado, y Escape cierra', (tester) async {
    await _ficha(
      tester,
      json: _json(
        media: [
          _foto,
          {..._foto, 'id': 'f2'},
        ],
      ),
    );
    await _pulsar(tester, find.byKey(const ValueKey('foto-f1')));
    expect(find.text('1 de 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('2 de 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('2 de 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Foto anterior'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cerrar'), findsNothing);
  });

  testWidgets('quien la subió quita la foto y desaparece de la ficha', (tester) async {
    final llamadas = await _ficha(
      tester,
      json: _json(media: [_foto]),
      userId: 'u9',
    );
    await _pulsar(tester, find.byKey(const ValueKey('foto-f1')));
    await _pulsar(tester, find.text('Quitar foto'));
    await _pulsar(tester, find.text('Sí, quitar la foto'));
    final envio = llamadas.where((r) => r.method != 'GET').single;
    expect(envio.method, 'DELETE');
    expect(envio.url.path, '/api/v1/media/f1');
    expect(find.byType(Galeria), findsNothing);
  });

  testWidgets('sin persona o sin nombre no hay enlace', (tester) async {
    await _ficha(tester);
    expect(find.textContaining('Más historias de'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _ficha(tester, json: _json(persona: 'p9', nombre: null));
    expect(find.textContaining('Más historias de'), findsNothing);
  });

  testWidgets('el enlace lleva a la página de la persona', (tester) async {
    final llamadas = await _ficha(tester, json: _json(persona: 'p9'));
    await _pulsar(tester, find.text('Más historias de Carmen Ruiz'));
    expect(find.byType(PersonaPage), findsOneWidget);
    expect(llamadas.map((r) => r.url.path), contains('/api/v1/people/p9'));
  });

  testWidgets('no desborda a 320 px con la letra al doble', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _ficha(
      tester,
      json: _json(
        media: [
          _foto,
          {..._foto, 'id': 'f2', 'url': '/api/v1/media/f2'},
        ],
        persona: 'p9',
      ),
      userId: 'u9',
      pantalla: const Size(320, 4000),
    );
    expect(tester.takeException(), isNull);
  });
}
