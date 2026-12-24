import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/avisos_push.dart';
import 'package:voces/pages/story_page.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/reproductor.dart';

import 'apoyo/canal_falso.dart';

Map<String, dynamic> _json({String status = 'published', bool deceased = false, String author = 'u9'}) => {
  'id': 's1',
  'number': 142,
  'title': 'La noche que se heló la fuente',
  'body': 'Aquel invierno bajó tanto el frío.\n\nPor la mañana los críos patinaban en el pilón.',
  'narrator_name': 'Carmen Ruiz',
  'narrator_relation': 'abuela',
  'narrator_deceased': deceased,
  'decade_approx': 1950,
  'license': 'CC-BY-SA-4.0',
  'status': status,
  'category': 'anecdota',
  'author_id': author,
  'author_name': 'Lucía Ortega',
  'place': {'id': 'p1', 'name': 'Plaza Mayor', 'latitude': 41.8, 'longitude': -2.4},
  'media': [],
};

Future<List<String>> _ficha(
  WidgetTester tester, {
  Map<String, dynamic>? json,
  String? rol,
  String userId = 'u1',
  Size ventana = const Size(412, 2400),
  bool avisos = false,
}) async {
  tester.view.physicalSize = ventana;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = <String>[];
  var actual = json ?? _json();
  final api = VocesApi(
    client: MockClient((request) async {
      llamadas.add('${request.method} ${request.url.path}');
      if (request.url.path.endsWith('/push/places')) {
        return http.Response(
          jsonEncode({'id': 'w1', 'name': 'Plaza Mayor', 'latitude': 41.8, 'longitude': -2.4, 'radius_m': 2000}),
          201,
        );
      }
      if (request.url.path.contains('/push/')) return http.Response(jsonEncode({'vapid_public_key': null}), 200);
      if (request.url.path.endsWith('/unpublish')) actual = {...actual, 'status': 'pending_review'};
      if (request.url.path.endsWith('/publish')) actual = {...actual, 'status': 'published'};
      if (request.url.path.endsWith('/reject')) actual = {...actual, 'status': 'rejected'};
      return http.Response(jsonEncode(actual), 200);
    }),
  );
  if (rol != null) api.account = Account(token: 't', id: userId, displayName: 'Ana', role: rol, email: 'a@b.c');
  if (avisos) {
    SharedPreferences.setMockInitialValues({});
    AvisosPush.instancia = AvisosPush(api: api, canal: CanalFalso());
    addTearDown(() => AvisosPush.instancia = null);
  }
  await tester.pumpWidget(
    ApiScope(
      api: api,
      child: MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        home: StoryPage(story: StoryPin.fromJson(actual), conTeselas: false),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return llamadas;
}

void main() {
  testWidgets('la ficha enseña el sitio, quién la contaba, lo que cuenta y la licencia en llano', (tester) async {
    await _ficha(tester);
    expect(find.text('La noche que se heló la fuente'), findsOneWidget);
    expect(find.text('Plaza Mayor · Años 50'), findsOneWidget);
    expect(find.text('Lo cuenta Carmen Ruiz, abuela. Lo guardó Lucía Ortega.'), findsOneWidget);
    expect(find.text(categoryLabel('anecdota')), findsOneWidget);
    expect(find.text('Por la mañana los críos patinaban en el pilón.'), findsOneWidget);
    expect(find.textContaining('Compartir igual', findRichText: true), findsOneWidget);
    expect(find.text('Ver en el mapa'), findsOneWidget);
    expect(find.bySemanticsLabel('Ver en el mapa'), findsWidgets);
    expect(find.text('Copiar el enlace'), findsOneWidget);
    expect(find.byTooltip('Volver'), findsOneWidget);
    expect(find.byTooltip('Compartir'), findsOneWidget);
    expect(find.text('vocesdellugar.org/historia/s1'), findsOneWidget);
    expect(find.text('Herramientas de moderación'), findsNothing);
  });

  testWidgets('a 360×640 con la letra al doble no se desborda', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _ficha(
      tester,
      rol: 'admin',
      json: _json(status: 'pending_review', deceased: true),
      ventana: const Size(360, 640),
      avisos: true,
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Publicar en el mapa'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Volver').hitTestable(), findsOneWidget);
  });

  testWidgets('si el narrador falleció lleva el sello del permiso de la familia', (tester) async {
    await _ficha(tester, json: _json(deceased: true));
    expect(find.text('Permiso de la familia'), findsOneWidget);
    expect(find.textContaining('Lo contaba Carmen Ruiz'), findsOneWidget);
  });

  testWidgets('quien modera retira del mapa tras confirmarlo', (tester) async {
    final llamadas = await _ficha(tester, rol: 'curator');
    await tester.ensureVisible(find.text('Retirar del mapa'));
    await tester.tap(find.text('Retirar del mapa'));
    await tester.pumpAndSettle();
    expect(find.text('¿Retirar del mapa?'), findsOneWidget);
    await tester.tap(find.text('Sí, retirar del mapa'));
    await tester.pumpAndSettle();
    expect(llamadas, contains('POST /api/v1/stories/s1/unpublish'));
    expect(find.text('Retirada. Ya no está en el mapa.'), findsOneWidget);
    expect(find.text('Deshacer'), findsOneWidget);
  });

  testWidgets('quien modera publica una en revisión con su mensaje exacto', (tester) async {
    final llamadas = await _ficha(
      tester,
      rol: 'admin',
      json: _json(status: 'pending_review'),
    );
    expect(find.text('En revisión'), findsOneWidget);
    await tester.ensureVisible(find.text('Publicar en el mapa'));
    await tester.tap(find.text('Publicar en el mapa'));
    await tester.pumpAndSettle();
    expect(find.text('¿Publicar en el mapa?'), findsOneWidget);
    await tester.tap(find.text('Sí, publicar en el mapa'));
    await tester.pumpAndSettle();
    expect(llamadas, contains('POST /api/v1/stories/s1/publish'));
    expect(find.text('Publicada. Ya está en el mapa.'), findsOneWidget);
  });

  testWidgets('rechazar pide confirmación y lo dice exactamente', (tester) async {
    await _ficha(
      tester,
      rol: 'admin',
      json: _json(status: 'pending_review'),
    );
    await tester.ensureVisible(find.text('Rechazar'));
    await tester.tap(find.text('Rechazar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Rechazar esta historia?'), findsOneWidget);
    await tester.tap(find.text('Sí, rechazar'));
    await tester.pumpAndSettle();
    expect(find.text('Rechazada. No llegará al mapa.'), findsOneWidget);
  });

  testWidgets('quien la subió la corrige mientras está en revisión', (tester) async {
    await _ficha(
      tester,
      rol: 'contributor',
      userId: 'u9',
      json: _json(status: 'pending_review'),
    );
    expect(find.text('Corregir'), findsOneWidget);
    await tester.ensureVisible(find.text('Corregir'));
    await tester.tap(find.text('Corregir'));
    await tester.pumpAndSettle();
    expect(find.text('Corregir la historia'), findsOneWidget);
    expect(find.text('Guardar la corrección'), findsOneWidget);
  });

  testWidgets('«Esta historia no está» ofrece solo ir al mapa', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: vdlTheme(VdlColors.claro, Brightness.light), home: const HistoriaNoEsta()),
    );
    expect(find.text('Esta historia no está'), findsOneWidget);
    expect(find.text('Ir al mapa'), findsOneWidget);
    expect(find.byType(BotonPlaca), findsOneWidget);
  });

  group('reproductor', () {
    Future<void> vista(
      WidgetTester tester,
      EstadoReproductor estado, {
      double velocidad = 1,
      List<Duration>? idas,
    }) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: vdlTheme(VdlColors.claro, Brightness.light),
          home: Scaffold(
            body: ReproductorVista(
              titulo: 'La fuente',
              estado: estado,
              posicion: const Duration(seconds: 62),
              duracion: const Duration(seconds: 252),
              velocidad: velocidad,
              onAlternar: () {},
              onIr: (d) => idas?.add(d),
              onVelocidad: () {},
            ),
          ),
        ),
      );
    }

    testWidgets('dice en qué está, el tiempo y ofrece saltos de 10 s', (tester) async {
      final idas = <Duration>[];
      await vista(tester, EstadoReproductor.pausa, idas: idas);
      expect(find.text('En pausa'), findsOneWidget);
      expect(find.text('1:02 / 4:12'), findsOneWidget);
      await tester.tap(find.byTooltip('Atrás 10 segundos'));
      await tester.tap(find.byTooltip('Adelante 10 segundos'));
      expect(idas, [const Duration(seconds: 52), const Duration(seconds: 72)]);
    });

    testWidgets('el botón de 64 dice «Pausar» mientras suena', (tester) async {
      await vista(tester, EstadoReproductor.sonando);
      expect(find.text('Escuchando'), findsOneWidget);
      expect(find.bySemanticsLabel('Pausar'), findsOneWidget);
    });

    test('las velocidades se escriben con coma', () {
      expect(velocidades.map(etiquetaVelocidad), ['1×', '0,75×', '1,25×']);
    });
  });

  testWidgets('«Avisarme de lo nuevo aquí» pide los avisos y vigila el sitio', (tester) async {
    final llamadas = await _ficha(tester, rol: 'contributor', avisos: true);
    final enlace = find.text('Avisarme de lo nuevo aquí');
    await tester.ensureVisible(enlace);
    await tester.tap(enlace);
    await tester.pumpAndSettle();
    expect(llamadas, containsAllInOrder(['PUT /api/v1/push/devices', 'POST /api/v1/push/places']));
    expect(find.text('Te avisaremos de las historias nuevas a 2 km de Plaza Mayor.'), findsOneWidget);
  });

  testWidgets('sin cuenta, para vigilar un sitio pide entrar', (tester) async {
    final llamadas = await _ficha(tester, avisos: true);
    final enlace = find.text('Avisarme de lo nuevo aquí');
    await tester.ensureVisible(enlace);
    await tester.tap(enlace);
    await tester.pumpAndSettle();
    expect(find.text('Entra en tu cuenta para que te avisemos.'), findsOneWidget);
    expect(llamadas.where((l) => l.contains('/push/')), isEmpty);
  });

  testWidgets('donde no hay avisos no se ofrece vigilar', (tester) async {
    await _ficha(tester, rol: 'contributor');
    expect(find.text('Avisarme de lo nuevo aquí'), findsNothing);
  });
}
