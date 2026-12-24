import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voces/ui/cosas.dart';

import 'ayuda.dart';

/// Las que acepta la API en `symbol` (`SYMBOLS` en `voces/schemas.py`).
const _api = {
  ...{'pan', 'taza', 'cantaro', 'pez', 'bombilla', 'vela', 'farolillo', 'luna'},
  ...{'campana', 'reloj', 'radio', 'guitarra', 'balon', 'bici', 'tren', 'barco'},
  ...{'llave', 'tijeras', 'sombrero', 'carta', 'libro', 'camara', 'arbol', 'flor'},
};

void main() {
  test('son las mismas que acepta la API', () {
    expect(Cosa.todas.map((c) => c.clave).toSet(), _api);
    expect(Cosa.todas, hasLength(_api.length));
    expect(Cosa.todas.map((c) => c.nombre).toSet(), hasLength(_api.length));
  });

  test('una que esta versión no conoce se ve como un libro', () {
    expect(Cosa.de('dragon').clave, 'libro');
  });

  testWidgets('todas se dibujan, con borde, sin él y apagadas', (tester) async {
    await montar(
      tester,
      Wrap(
        children: [
          for (final c in Cosa.todas) ...[
            DibujoCosa(c.clave, lado: 20, borde: true),
            DibujoCosa(c.clave, lado: 20, borde: false),
            DibujoCosa(c.clave, lado: 20, apagada: true),
          ],
        ],
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
