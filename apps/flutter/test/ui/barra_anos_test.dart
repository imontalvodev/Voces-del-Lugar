import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voces/story_format.dart';
import 'package:voces/ui/barra_anos.dart';

import 'ayuda.dart';

class _Prueba extends StatefulWidget {
  const _Prueba(this.elegidas);

  final List<int> elegidas;

  @override
  State<_Prueba> createState() => _PruebaState();
}

class _PruebaState extends State<_Prueba> {
  int? _epoca;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: BarraAnos(
      cuantas: const {1950: 2, 1970: 5},
      elegida: _epoca,
      onElegir: (e) => setState(() {
        _epoca = e;
        widget.elegidas.add(e);
      }),
    ),
  );
}

void main() {
  test('cada año cae en su época', () {
    expect([null, 1850, 1939, 1940, 1949, 1968, 1999, 2004, 2026, 2044].map(epocaDe), [
      sinFecha,
      1930,
      1930,
      1940,
      1940,
      1960,
      1990,
      2000,
      2020,
      2020,
    ]);
    expect(nombreEpoca(1930), 'Antes de 1940');
    expect(nombreEpoca(1960), 'Años 60');
    expect(nombreEpoca(sinFecha), 'Sin fecha');
  });

  testWidgets('tocar y arrastrar eligen la década de debajo del dedo', (tester) async {
    final elegidas = <int>[];
    await montar(tester, _Prueba(elegidas));
    await tester.tap(find.text('60'));
    await tester.pumpAndSettle();
    expect(elegidas, [1960]);
    final dedo = await tester.startGesture(tester.getCenter(find.text('60')));
    for (var i = 0; i < 6; i++) {
      await dedo.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await dedo.up();
    await tester.pumpAndSettle();
    expect(elegidas, [1960, 1970, 1980, 1990]);
  });

  testWidgets('las que no tienen fecha no aplastan las barras', (tester) async {
    Future<double> alto(Map<int, int> cuantas) async {
      await montar(
        tester,
        SizedBox(
          width: 300,
          child: BarraAnos(cuantas: cuantas, elegida: null, onElegir: (_) {}),
        ),
      );
      final barras = find.byWidgetPredicate(
        (w) => w is Container && w.margin == const EdgeInsets.symmetric(horizontal: 3),
      );
      return [for (final e in barras.evaluate()) e.size!.height].reduce((a, b) => a > b ? a : b);
    }

    expect(await alto({1950: 3, 1960: 1, sinFecha: 200}), await alto({1950: 3, 1960: 1}));
  });

  testWidgets('con el teclado y con el lector se pasa de una a otra', (tester) async {
    final semantica = tester.ensureSemantics();
    final elegidas = <int>[];
    await montar(tester, _Prueba(elegidas));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    // Sin ninguna elegida se empieza por la que más historias tiene.
    expect(elegidas, [1970]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(elegidas.last, 1960);
    final barra = find.bySemanticsLabel('Época');
    expect(tester.getSemantics(barra).value, 'Años 60, 0 historias');
    tester.semantics.performAction(find.semantics.byLabel('Época'), SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(barra).value, 'Años 50, 2 historias');
    semantica.dispose();
  });
}
