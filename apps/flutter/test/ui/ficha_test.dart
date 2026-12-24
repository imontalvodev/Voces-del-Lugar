import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/sello.dart';

import 'ayuda.dart';

FichaHistoria _ficha({String? audio = '4:12', EstadoSello? sello, bool compacta = false, VoidCallback? onTap}) {
  return FichaHistoria(
    titulo: 'La noche que se heló la fuente',
    lugar: 'Plaza Mayor',
    categoria: 'anecdota',
    epoca: 'Años 50',
    contadaPor: 'Carmen Ruiz, abuela',
    duracionAudio: audio,
    sello: sello,
    compacta: compacta,
    onTap: onTap ?? () {},
  );
}

void main() {
  group('textos de la ficha', () {
    test('el número va con cuatro cifras', () {
      expect(numeroFicha(142), 'Nº 0142');
      expect(numeroFicha(7), 'Nº 0007');
      expect(numeroFicha(12345), 'Nº 12345');
    });

    test('quién la cuenta, como en el diseño', () {
      expect(contadaPor('Carmen Ruiz', 'abuela', deceased: false), 'Carmen Ruiz, abuela');
      expect(contadaPor('Julián Ortega', 'bisabuelo', deceased: true), 'Julián Ortega, bisabuelo (fallecido)');
      expect(contadaPor(null, 'un vecino', deceased: false), 'Un vecino (sin nombre)');
      expect(contadaPor('Carmen', null, deceased: false), 'Carmen');
      expect(contadaPor('  ', '', deceased: false), 'una persona anónima');
    });

    test('la duración del audio como 4:12', () {
      expect(duracionCorta(252), '4:12');
      expect(duracionCorta(65), '1:05');
      expect(duracionCorta(null), isNull);
    });
  });

  testWidgets('título, lugar, tipo, época, quién la cuenta y audio, sin número', (tester) async {
    await montar(tester, SizedBox(width: 760, child: _ficha()));
    expect(find.textContaining('Nº'), findsNothing);
    expect(find.text('La noche que se heló la fuente'), findsOneWidget);
    expect(find.text('Plaza Mayor'), findsOneWidget);
    final tipo = tester.widget<Icon>(find.byIcon(TipoVisual.de('anecdota').icono));
    expect(tipo.color, TipoVisual.de('anecdota').texto(Brightness.light));
    expect(find.text('Años 50 · Carmen Ruiz, abuela'), findsOneWidget);
    expect(find.byIcon(LucideIcons.play), findsOneWidget);
    expect(find.text('4:12'), findsOneWidget);
    final play = find.byKey(const Key('ficha-play'));
    expect(tester.getSize(play), const Size(56, 56));
    expect((tester.widget<Container>(play).decoration as BoxDecoration).color, claro.filete);
  });

  testWidgets('la ficha de una historia de la API, con audio sin duración conocida', (tester) async {
    final semantica = tester.ensureSemantics();
    final h = StoryPin.fromJson({
      'id': 's1',
      'number': 98,
      'title': 'La procesión que cambió de calle',
      'narrator_name': 'Julián Ortega',
      'narrator_relation': 'bisabuelo',
      'narrator_deceased': true,
      'decade_approx': 1920,
      'license': 'CC-BY-SA-4.0',
      'status': 'published',
      'category': 'tradicion',
      'place': {'id': 'p', 'name': 'Calle Real', 'latitude': 41.8, 'longitude': -2.4},
      'media': [
        {'id': 'm', 'url': '/api/v1/media/m'},
      ],
    });
    await montar(tester, SizedBox(width: 760, child: FichaHistoria.de(h, onTap: () {})));
    expect(find.textContaining('Nº'), findsNothing);
    expect(find.text('Años 20 · Julián Ortega, bisabuelo (fallecido)'), findsOneWidget);
    expect(find.byIcon(LucideIcons.play), findsOneWidget);
    expect(find.text('Texto'), findsNothing);
    final nodo = tester.getSemantics(find.text('La procesión que cambió de calle'));
    expect(nodo.label, contains('Contada por Julián Ortega, bisabuelo (fallecido). Audio'));
    semantica.dispose();
  });

  testWidgets('sin audio dice «Texto»', (tester) async {
    await montar(tester, SizedBox(width: 760, child: _ficha(audio: null)));
    expect(tester.widget<Text>(find.text('Texto')).style!.color, claro.piedra);
    expect(find.byIcon(LucideIcons.play), findsNothing);
  });

  testWidgets('en caja: superficie, radio 18, sombra suave y sin borde', (tester) async {
    await montar(tester, SizedBox(width: 760, child: _ficha()));
    final d = decoracion(tester, find.byType(FichaHistoria));
    expect(d.color, claro.superficie);
    expect(d.border, isNull);
    expect(d.borderRadius, BorderRadius.circular(18));
    expect(d.boxShadow, [sombraPlaca(claro)]);
  });

  testWidgets('compacta: fila sin caja ni lugar, con una línea debajo', (tester) async {
    await montar(tester, SizedBox(width: 760, child: _ficha(compacta: true)));
    final d = decoracion(tester, find.byType(FichaHistoria));
    expect(d.color, isNull);
    expect(d.boxShadow, isEmpty);
    expect(find.text('Plaza Mayor'), findsNothing);
    final linea = tester.widget<Container>(find.byKey(const Key('ficha-linea'))).decoration as BoxDecoration;
    expect((linea.border as Border).bottom, BorderSide(color: claro.filete));
    expect(tester.widget<Text>(find.text('La noche que se heló la fuente')).style!.fontSize, 20);
  });

  testWidgets('toda la ficha es un solo botón que se lee entero', (tester) async {
    final semantica = tester.ensureSemantics();
    var abierta = 0;
    await montar(tester, SizedBox(width: 760, child: _ficha(compacta: true, onTap: () => abierta++)));
    await tester.tap(find.text('Años 50 · Carmen Ruiz, abuela'));
    expect(abierta, 1);
    final nodo = tester.getSemantics(find.text('La noche que se heló la fuente'));
    expect(
      nodo.label,
      'La noche que se heló la fuente. Plaza Mayor. Anécdota, Años 50. '
      'Contada por Carmen Ruiz, abuela. Audio, 4:12',
    );
    expect(nodo.flagsCollection.isButton, isTrue);
    semantica.dispose();
  });

  testWidgets('con sello lo enseña encima del título', (tester) async {
    await montar(tester, SizedBox(width: 760, child: _ficha(sello: EstadoSello.enRevision)));
    final sello = tester.getRect(find.text('En revisión'));
    final titulo = tester.getRect(find.text('La noche que se heló la fuente'));
    expect(sello.bottom, lessThanOrEqualTo(titulo.top));
  });

  testWidgets('en un móvil estrecho y con la letra al doble no se desborda', (tester) async {
    for (final compacta in [true, false]) {
      for (final audio in ['4:12', null]) {
        await montar(
          tester,
          SizedBox(
            width: 288,
            child: _ficha(audio: audio, compacta: compacta, sello: EstadoSello.permisoFamilia),
          ),
          escala: 2,
          ventana: const Size(320, 1000),
        );
        expect(tester.takeException(), isNull, reason: 'compacta $compacta, audio $audio');
      }
    }
  });
}
