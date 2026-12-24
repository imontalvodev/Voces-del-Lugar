import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voces/api.dart';
import 'package:voces/ui/buscador.dart';

import 'ayuda.dart';

void main() {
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
