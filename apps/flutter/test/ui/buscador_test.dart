import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voces/api.dart';
import 'package:voces/ui/buscador.dart';

import 'ayuda.dart';

http.Response _json(Object cuerpo, [int estado = 200]) =>
    http.Response(jsonEncode(cuerpo), estado, headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, Object?> _historia(String titulo) => {
  'id': titulo,
  'title': titulo,
  'license': 'CC0-1.0',
  'status': 'published',
  'narrator_name': 'Carmen Ruiz',
  'decade_approx': 1950,
  'place': {'id': 'p', 'name': 'Plaza Mayor', 'latitude': 40.4, 'longitude': -1.4},
};

final _sitio = {'label': 'Albarracín, Teruel, España', 'latitude': 40.4, 'longitude': -1.4, 'kind': 'town'};

bool _deHistorias(http.BaseRequest r) => r.url.path.endsWith('/stories/search');

Future<void> _buscador(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) responder, {
  ValueChanged<StoryPin>? onHistoria,
}) => montar(
  tester,
  SizedBox(
    width: 360,
    child: BuscadorLugares(
      api: VocesApi(client: MockClient(responder)),
      onLugar: (_) {},
      onHistoria: onHistoria,
    ),
  ),
);

Future<void> _escribir(WidgetTester tester, String texto) async {
  await tester.enterText(find.byType(TextField), texto);
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('salen los dos grupos con su cabecera', (tester) async {
    await _buscador(tester, (r) async => _json([_deHistorias(r) ? _historia('El pozo') : _sitio]), onHistoria: (_) {});
    await _escribir(tester, 'Alb');

    expect(find.text('Historias'), findsOneWidget);
    expect(find.text('El pozo'), findsOneWidget);
    expect(find.text('Plaza Mayor'), findsOneWidget);
    expect(find.text('Años 50 · Carmen Ruiz'), findsOneWidget);
    expect(find.text('Sitios'), findsOneWidget);
    expect(find.text('Albarracín'), findsOneWidget);
  });

  testWidgets('las historias salen sin esperar a los sitios y el campo no se rehace', (tester) async {
    final sitios = Completer<http.Response>();
    await _buscador(
      tester,
      (r) => _deHistorias(r) ? Future.value(_json([_historia('El pozo')])) : sitios.future,
      onHistoria: (_) {},
    );
    final antes = tester.state(find.byType(EditableText));

    await tester.enterText(find.byType(TextField), 'Alb');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('El pozo'), findsOneWidget);
    expect(find.text('Buscando lugares…'), findsOneWidget);
    expect(tester.state(find.byType(EditableText)), same(antes));

    sitios.complete(_json([_sitio]));
    await tester.pumpAndSettle();
    expect(find.text('Albarracín'), findsOneWidget);
    expect(tester.state(find.byType(EditableText)), same(antes));
  });

  testWidgets('si fallan las historias salen los sitios', (tester) async {
    await _buscador(tester, (r) async => _deHistorias(r) ? _json({}, 500) : _json([_sitio]), onHistoria: (_) {});
    await _escribir(tester, 'Alb');
    expect(find.text('Albarracín'), findsOneWidget);
    expect(find.text('Historias'), findsNothing);
  });

  testWidgets('si fallan los sitios salen las historias', (tester) async {
    await _buscador(
      tester,
      (r) async => _deHistorias(r) ? _json([_historia('El pozo')]) : _json({}, 500),
      onHistoria: (_) {},
    );
    await _escribir(tester, 'Alb');
    expect(find.text('El pozo'), findsOneWidget);
    expect(find.text('Sitios'), findsNothing);
  });

  testWidgets('sin resultados en ninguna lo dice', (tester) async {
    await _buscador(tester, (_) async => _json([]), onHistoria: (_) {});
    await _escribir(tester, 'Alb');
    expect(find.text('No encontramos nada con eso.'), findsOneWidget);
  });

  testWidgets('elegir una historia avisa y cierra la caja', (tester) async {
    StoryPin? elegida;
    await _buscador(
      tester,
      (r) async => _json([_deHistorias(r) ? _historia('El pozo') : _sitio]),
      onHistoria: (h) => elegida = h,
    );
    await _escribir(tester, 'Alb');
    await tester.tap(find.text('El pozo'));
    await tester.pumpAndSettle();

    expect(elegida?.id, 'El pozo');
    expect(find.text('Historias'), findsNothing);
    expect(find.text('Sitios'), findsNothing);
    expect(find.text('No encontramos nada con eso.'), findsNothing);
  });

  testWidgets('sin onHistoria no se buscan historias', (tester) async {
    final rutas = <String>[];
    await _buscador(tester, (r) async {
      rutas.add(r.url.path);
      return _json([]);
    });
    await _escribir(tester, 'Alb');
    expect(rutas, isNotEmpty);
    expect(rutas.where((p) => p.endsWith('/stories/search')), isEmpty);
  });

  testWidgets('no hace caso de la respuesta atrasada de un texto anterior', (tester) async {
    final vieja = Completer<http.Response>();
    await _buscador(
      tester,
      (r) => r.url.queryParameters['q'] == 'Al' ? vieja.future : Future.value(_json([_historia('La nueva')])),
      onHistoria: (_) {},
    );
    await tester.enterText(find.byType(TextField), 'Al');
    await tester.pump(const Duration(milliseconds: 300));
    await _escribir(tester, 'Be');
    vieja.complete(_json([_historia('La vieja')]));
    await tester.pumpAndSettle();

    expect(find.text('La nueva'), findsOneWidget);
    expect(find.text('La vieja'), findsNothing);
  });

  testWidgets('el campo no se rehace cuando salen y se van los resultados', (tester) async {
    final api = VocesApi(client: MockClient((_) async => http.Response(jsonEncode([]), 200)));
    await montar(
      tester,
      SizedBox(
        width: 360,
        child: BuscadorLugares(api: api, onLugar: (_) {}),
      ),
    );
    final antes = tester.state(find.byType(EditableText));

    await tester.enterText(find.byType(TextField), 'Alb');
    await tester.pump();
    expect(find.text('Buscando lugares…'), findsOneWidget);
    expect(tester.state(find.byType(EditableText)), same(antes));

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('No encontramos ese sitio'), findsOneWidget);
    expect(tester.state(find.byType(EditableText)), same(antes));

    await tester.tap(find.bySemanticsLabel('Borrar la búsqueda'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(EditableText)), same(antes));
    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
  });
}
