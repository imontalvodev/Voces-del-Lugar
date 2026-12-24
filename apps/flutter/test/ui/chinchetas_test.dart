import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:voces/api.dart';
import 'package:voces/ui/chinchetas.dart';

import 'ayuda.dart';

Lugar lugar(String id, double lng, {int historias = 1, double lat = 0, String titulo = 'Uno'}) => Lugar(
  id: id,
  nombre: 'Sitio $id',
  punto: LatLng(lat, lng),
  historias: [
    for (var i = 0; i < historias; i++)
      StoryPin(
        id: '$id-$i',
        title: titulo,
        body: null,
        narratorName: null,
        license: 'CC BY',
        status: 'published',
        category: 'leyenda',
        placeId: id,
        placeName: 'Sitio $id',
        point: LatLng(lat, lng),
        mediaUrls: const [],
      ),
  ],
);

List<List<String>> ids(List<Grupo> grupos) => [
  for (final g in grupos) [for (final l in g.lugares) l.id],
];

const largo = 'Una historia con un título bastante largo para ocupar dos líneas';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('agrupar', () {
    // A zoom 10 hay unos 36 px entre los dos; a zoom 12, unos 146.
    final cerca = [lugar('a', 0), lugar('b', 0.05, historias: 2)];

    test('junta por distancia según el zoom', () {
      final lejos = agrupar(cerca, 10);
      expect(ids(lejos), [
        ['b', 'a'],
      ]);
      expect(lejos.single.historias, 3);
      expect(lejos.single.solo, isFalse);
      expect(lejos.single.punto.longitude, closeTo(0.025, 1e-9));

      final dentro = agrupar(cerca, 12);
      expect(ids(dentro), [
        ['b'],
        ['a'],
      ]);
      expect(dentro.first.punto, const LatLng(0, 0.05));
    });

    test('no depende del orden de la lista', () {
      final lista = [lugar('c', 0.1), lugar('a', 0), lugar('b', 0.05)];
      expect(ids(agrupar(lista, 10)), ids(agrupar(lista.reversed.toList(), 10)));
    });

    test('el sitio aparte ni se junta ni absorbe', () {
      final lista = [...cerca, lugar('c', 0.02)];
      expect(ids(agrupar(lista, 10, aparte: 'b')), [
        ['b'],
        ['a', 'c'],
      ]);
    });

    test('con mil sitios no pierde ninguna historia', () {
      final lista = [
        for (var i = 0; i < 1000; i++) lugar('$i', (i % 40) * 0.01, lat: (i ~/ 40) * 0.01, historias: 1 + i % 3),
      ];
      final grupos = agrupar(lista, 11);
      expect(grupos.fold<int>(0, (s, g) => s + g.historias), lista.fold<int>(0, (s, l) => s + l.historias.length));
      expect(grupos.expand((g) => g.lugares).map((l) => l.id).toSet(), hasLength(1000));
    });
  });

  group('rotulos', () {
    // A zoom 14 hay unos 117 px entre los dos.
    final par = [lugar('a', 0, historias: 2, titulo: largo), lugar('b', 0.01)];

    test('solo los que no pisan nada', () {
      expect(rotulos(agrupar(par, 14), 14, TextScaler.noScaling), {'b': 'Uno'});
    });

    test('ninguno de lejos', () {
      expect(rotulos(agrupar(par, 13), 13, TextScaler.noScaling), isEmpty);
    });

    test('dos rótulos no se pisan entre sí', () {
      final juntos = [lugar('a', 0, titulo: largo), lugar('b', 0, lat: -0.0005, titulo: largo)];
      final grupos = [
        for (final l in juntos) Grupo([l]),
      ];
      expect(rotulos(grupos, 16, TextScaler.noScaling), hasLength(1));
    });
  });

  testWidgets('la chincheta dice su sitio, lleva el número y se toca', (tester) async {
    final semantica = tester.ensureSemantics();
    var toques = 0;
    await montar(tester, Chincheta(lugar: lugar('a', 0, historias: 2), onTap: () => toques++));

    expect(find.bySemanticsLabel('Sitio a: 2 historias'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(tester.getSize(find.byType(Chincheta)), Chincheta.medida());
    await tester.tap(find.byType(Chincheta));
    expect(toques, 1);
    semantica.dispose();
  });

  testWidgets('elegida crece, lo dice y con una historia no lleva número', (tester) async {
    final semantica = tester.ensureSemantics();
    await montar(tester, Chincheta(lugar: lugar('a', 0), elegida: true, onTap: () {}));

    expect(find.bySemanticsLabel('Sitio a: 1 historia, seleccionado'), findsOneWidget);
    expect(find.text('1'), findsNothing);
    expect(tester.getSize(find.byType(Chincheta)), Chincheta.medida(elegida: true));
    semantica.dispose();
  });

  testWidgets('el círculo de grupo dice historias y sitios', (tester) async {
    final semantica = tester.ensureSemantics();
    var toques = 0;
    await montar(
      tester,
      CirculoGrupo(grupo: Grupo([lugar('a', 0, historias: 2), lugar('b', 0)]), onTap: () => toques++),
    );

    expect(find.bySemanticsLabel('3 historias en 2 sitios. Acercar'), findsOneWidget);
    await tester.tap(find.byType(CirculoGrupo));
    expect(toques, 1);
    semantica.dispose();
  });

  test('el círculo crece con las historias', () {
    expect(CirculoGrupo.lado(2), 48);
    expect(CirculoGrupo.lado(9), 48);
    expect(CirculoGrupo.lado(100), inExclusiveRange(48, 76));
    expect(CirculoGrupo.lado(200), 76);
    expect(CirculoGrupo.lado(5000), 76);
  });

  testWidgets('el sitio nuevo tiene etiqueta', (tester) async {
    final semantica = tester.ensureSemantics();
    await montar(tester, const PinNuevo());

    expect(find.bySemanticsLabel('Sitio elegido'), findsOneWidget);
    expect(tester.getSize(find.byType(PinNuevo)), PinNuevo.medida);
    semantica.dispose();
  });

  testWidgets('con la letra al doble no desborda', (tester) async {
    await montar(
      tester,
      Column(
        children: [
          Chincheta(lugar: lugar('a', 0, historias: 120), rotulo: largo, onTap: () {}),
          CirculoGrupo(grupo: Grupo([lugar('b', 0, historias: 1200), lugar('c', 0)]), onTap: () {}),
          const PinNuevo(),
        ],
      ),
      escala: 2,
      oscuro: true,
    );

    expect(find.text('999+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
