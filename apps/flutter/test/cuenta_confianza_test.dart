import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/links.dart';
import 'package:voces/pages/account_page.dart';
import 'package:voces/pages/borrar_cuenta_page.dart';
import 'package:voces/pages/legal_page.dart';
import 'package:voces/pages/recuperar_page.dart';
import 'package:voces/pages/revisar_page.dart';
import 'package:voces/theme/letra.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';

typedef _Responder = Future<http.Response> Function(http.Request request);

Future<(VocesApi, List<String>)> _montar(
  WidgetTester tester,
  Widget Function(VocesApi api) pagina, {
  String? rol,
  required _Responder responder,
  PreferenciaLetra? letra,
  Size pantalla = const Size(412, 2400),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = pantalla;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final llamadas = <String>[];
  final api = VocesApi(
    client: MockClient((r) {
      llamadas.add('${r.method} ${r.url.path}');
      return responder(r);
    }),
  );
  if (rol != null) {
    api.account = Account(token: 't', id: 'u1', displayName: 'Lucía Ortega', role: rol, email: 'lucia@correo.es');
  }
  await tester.pumpWidget(
    ApiScope(
      api: api,
      child: MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light),
        builder: (context, child) =>
            EscalaLetra(preferencia: letra ?? PreferenciaLetra(TamanoLetra.normal), child: child!),
        onGenerateRoute: vocesRoute,
        home: pagina(api),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (api, llamadas);
}

Future<void> _pulsar(WidgetTester tester, String texto) async {
  final boton = find.text(texto).last;
  await tester.ensureVisible(boton);
  await tester.pumpAndSettle();
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _escribir(WidgetTester tester, String campo, String texto) async {
  await tester.enterText(find.descendant(of: find.byKey(ValueKey(campo)), matching: find.byType(TextField)), texto);
}

Widget _cuenta(VocesApi api) => AccountPage(api: api, onChanged: () {}, onLeaveStory: () {});

http.Response _json(Object cuerpo, [int estado = 200]) =>
    http.Response(jsonEncode(cuerpo), estado, headers: {'content-type': 'application/json; charset=utf-8'});

Future<http.Response> _todoBien(http.Request r) async {
  final ruta = r.url.path;
  if (ruta.endsWith('/auth/reset')) return _json({'access_token': 'nuevo'});
  if (ruta.endsWith('/auth/me')) return _json({'id': 'u1', 'display_name': 'Lucía Ortega', 'role': 'narrator'});
  if (ruta.endsWith('/stories/mine') || ruta.endsWith('/stories/review')) return _json([]);
  return _json({});
}

Finder get _campoClaveBorrar => find.descendant(of: find.byType(BorrarCuentaPage), matching: find.byType(TextField));

void main() {
  group('recuperar la contraseña', () {
    testWidgets('desde Entrar, con el código y la clave nueva se acaba dentro', (tester) async {
      final cuerpos = <String, Object?>{};
      final (api, llamadas) = await _montar(
        tester,
        _cuenta,
        responder: (r) {
          if (r.method == 'POST') cuerpos[r.url.path] = jsonDecode(r.body);
          return _todoBien(r);
        },
      );
      await tester.enterText(find.byType(TextField).at(0), 'lucia@correo.es');
      await _pulsar(tester, 'He olvidado la contraseña');
      expect(find.byType(RecuperarPage), findsOneWidget);
      expect(find.text('lucia@correo.es'), findsOneWidget);

      await _pulsar(tester, 'Enviar el código');
      expect(cuerpos['/api/v1/auth/forgot'], {'email': 'lucia@correo.es'});

      await _escribir(tester, 'codigo', '123456');
      await _escribir(tester, 'clave', 'clave-nueva-1');
      await _pulsar(tester, 'Cambiar la contraseña');

      expect(cuerpos['/api/v1/auth/reset'], {
        'email': 'lucia@correo.es',
        'code': '123456',
        'password': 'clave-nueva-1',
      });
      expect(llamadas.indexOf('GET /api/v1/auth/me'), greaterThan(llamadas.indexOf('POST /api/v1/auth/reset')));
      expect(api.account?.email, 'lucia@correo.es');
      expect(find.byType(RecuperarPage), findsNothing);
      expect(find.text('Borrar mi cuenta'), findsOneWidget);
    });

    testWidgets('un código equivocado enseña el mensaje del servidor y no se mueve', (tester) async {
      final (api, _) = await _montar(
        tester,
        (api) => RecuperarPage(api: api, email: 'lucia@correo.es'),
        responder: (r) async => r.url.path.endsWith('/auth/reset')
            ? _json({'detail': 'El código no es válido o ha caducado'}, 400)
            : _json({}),
      );
      await _pulsar(tester, 'Enviar el código');
      await _escribir(tester, 'codigo', '000000');
      await _escribir(tester, 'clave', 'clave-nueva-1');
      await _pulsar(tester, 'Cambiar la contraseña');
      expect(find.text('El código no es válido o ha caducado'), findsOneWidget);
      expect(find.byKey(const ValueKey('codigo')), findsOneWidget);
      expect(api.account, isNull);
    });

    testWidgets('una contraseña corta se rechaza sin llamar al servidor', (tester) async {
      final (_, llamadas) = await _montar(
        tester,
        (api) => RecuperarPage(api: api, email: 'lucia@correo.es'),
        responder: _todoBien,
      );
      await _pulsar(tester, 'Enviar el código');
      await _escribir(tester, 'codigo', '123456');
      await _escribir(tester, 'clave', 'abuel');
      await _pulsar(tester, 'Cambiar la contraseña');
      expect(find.text('Tiene 5 caracteres. Necesita al menos 8.'), findsOneWidget);
      expect(llamadas, ['POST /api/v1/auth/forgot']);
    });

    testWidgets('si no se puede enviar el correo, lo dice y sigue en el primer paso', (tester) async {
      await _montar(
        tester,
        (api) => RecuperarPage(api: api, email: 'lucia@correo.es'),
        responder: (_) async => _json({'detail': 'El envío de correo no está disponible'}, 503),
      );
      await _pulsar(tester, 'Enviar el código');
      expect(find.text('El envío de correo no está disponible'), findsOneWidget);
      expect(find.byKey(const ValueKey('email')), findsOneWidget);
      expect(find.byKey(const ValueKey('codigo')), findsNothing);
    });
  });

  group('recuperar la contraseña a medias', () {
    testWidgets('cambiada pero sin poder entrar, lo dice y vuelve al formulario', (tester) async {
      final (api, _) = await _montar(
        tester,
        _cuenta,
        responder: (r) async => r.url.path.endsWith('/auth/me') ? _json({'detail': 'Error'}, 500) : _todoBien(r),
      );
      await tester.enterText(find.byType(TextField).at(0), 'lucia@correo.es');
      await _pulsar(tester, 'He olvidado la contraseña');
      await _pulsar(tester, 'Enviar el código');
      await _escribir(tester, 'codigo', '123456');
      await _escribir(tester, 'clave', 'clave-nueva-1');
      await _pulsar(tester, 'Cambiar la contraseña');
      expect(find.text('Contraseña cambiada. Ya puedes entrar con ella.'), findsOneWidget);
      expect(find.byType(RecuperarPage), findsNothing);
      expect(find.text('He olvidado la contraseña'), findsOneWidget);
      expect(api.account, isNull);
    });

    testWidgets('mientras cambia, el botón atrás del sistema no cierra la página', (tester) async {
      final respuesta = Completer<http.Response>();
      await _montar(
        tester,
        _cuenta,
        responder: (r) => r.url.path.endsWith('/auth/reset') ? respuesta.future : _todoBien(r),
      );
      await tester.enterText(find.byType(TextField).at(0), 'lucia@correo.es');
      await _pulsar(tester, 'He olvidado la contraseña');
      await _pulsar(tester, 'Enviar el código');
      await _escribir(tester, 'codigo', '123456');
      await _escribir(tester, 'clave', 'clave-nueva-1');
      await tester.ensureVisible(find.text('Cambiar la contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cambiar la contraseña'));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RecuperarPage), findsOneWidget);
      respuesta.complete(_json({'access_token': 'nuevo'}));
      await tester.pumpAndSettle();
      expect(find.byType(RecuperarPage), findsNothing);
    });
  });

  group('cola de revisión', () {
    testWidgets('enseña los motivos y el detalle de las denuncias', (tester) async {
      final historia = {
        'id': 'a',
        'title': 'Historia a',
        'license': 'CC-BY-SA-4.0',
        'status': 'pending_review',
        'place': {'id': 'pa', 'name': 'Calle del Ave María', 'latitude': 40.4, 'longitude': -3.7},
        'media': <Object>[],
        'reports': [
          {'reason': 'family', 'detail': 'Es mi abuela'},
          {'reason': 'spam', 'detail': null},
        ],
      };
      await _montar(
        tester,
        (api) => RevisarPage(api: api),
        rol: 'admin',
        responder: (_) async => _json([historia]),
      );
      await _pulsar(tester, 'Historia a');
      expect(find.text('Por qué espera'), findsOneWidget);
      expect(find.text('Lo pide la familia: Es mi abuela'), findsOneWidget);
      expect(find.text('Publicidad'), findsOneWidget);
    });
  });

  group('borrar la cuenta', () {
    Future<(VocesApi, List<Object?>)> abrir(WidgetTester tester, {bool claveMal = false}) async {
      final cuerpos = <Object?>[];
      final (api, _) = await _montar(
        tester,
        _cuenta,
        rol: 'narrator',
        responder: (r) async {
          if (r.url.path.endsWith('/auth/me/delete')) {
            cuerpos.add(jsonDecode(r.body));
            return claveMal ? _json({'detail': 'La contraseña no es correcta'}, 403) : http.Response('', 204);
          }
          return _todoBien(r);
        },
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('borrador_contar', jsonEncode({'titulo': 'A medias'}));
      await _pulsar(tester, 'Borrar mi cuenta');
      await tester.enterText(_campoClaveBorrar, 'mi-clave-1');
      return (api, cuerpos);
    }

    testWidgets('pide confirmación y al cancelar no borra nada', (tester) async {
      final (api, cuerpos) = await abrir(tester);
      await _pulsar(tester, 'Borrar mi cuenta');
      expect(find.text('¿Borrar tu cuenta?'), findsOneWidget);
      expect(cuerpos, isEmpty);
      await _pulsar(tester, 'Cancelar');
      expect(cuerpos, isEmpty);
      expect(api.account, isNotNull);
    });

    testWidgets('de entrada borra también las historias, sale y limpia el borrador', (tester) async {
      final (api, cuerpos) = await abrir(tester);
      await _pulsar(tester, 'Borrar mi cuenta');
      await _pulsar(tester, 'Borrar mi cuenta');
      expect(cuerpos, [
        {'password': 'mi-clave-1', 'keep_stories': false},
      ]);
      expect(api.account, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('borrador_contar'), isNull);
      expect(find.byType(BorrarCuentaPage), findsNothing);
      expect(find.text('Cuenta borrada.'), findsOneWidget);
    });

    testWidgets('se pueden dejar las publicadas sin nombre', (tester) async {
      final (_, cuerpos) = await abrir(tester);
      await _pulsar(tester, 'Dejar las publicadas sin mi nombre');
      await _pulsar(tester, 'Borrar mi cuenta');
      await _pulsar(tester, 'Borrar mi cuenta');
      expect(cuerpos, [
        {'password': 'mi-clave-1', 'keep_stories': true},
      ]);
    });

    testWidgets('con la contraseña mal lo dice y la sesión sigue abierta', (tester) async {
      final (api, _) = await abrir(tester, claveMal: true);
      await _pulsar(tester, 'Borrar mi cuenta');
      await _pulsar(tester, 'Borrar mi cuenta');
      expect(find.text('La contraseña no es correcta'), findsOneWidget);
      expect(find.byType(BorrarCuentaPage), findsOneWidget);
      expect(api.account, isNotNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('borrador_contar'), isNotNull);
    });
  });

  group('textos legales', () {
    for (final (nombre, rol) in [('sin sesión', null), ('con sesión', 'narrator')]) {
      testWidgets('se abren desde la cuenta $nombre', (tester) async {
        await _montar(tester, _cuenta, rol: rol, responder: _todoBien);
        for (final enlace in ['Privacidad', 'Condiciones']) {
          await _pulsar(tester, enlace);
          expect(find.byType(LegalPage), findsOneWidget);
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
          expect(find.byType(LegalPage), findsNothing);
        }
      });
    }
  });

  group('en un móvil pequeño con la letra muy grande no se desborda', () {
    final pantallas = <String, Widget Function(VocesApi api)>{
      'recuperar': (api) => RecuperarPage(api: api),
      'borrar cuenta': (api) => BorrarCuentaPage(api: api),
      'privacidad': (_) => const LegalPage.privacidad(),
      'condiciones': (_) => const LegalPage.condiciones(),
    };
    for (final MapEntry(key: nombre, value: crear) in pantallas.entries) {
      testWidgets(nombre, (tester) async {
        await _montar(
          tester,
          crear,
          rol: nombre == 'borrar cuenta' ? 'narrator' : null,
          responder: _todoBien,
          letra: PreferenciaLetra(TamanoLetra.muyGrande),
          pantalla: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
