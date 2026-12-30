import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, List<(String, int)>>> families() async {
    final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
    return {
      for (final family in manifest.cast<Map<String, dynamic>>())
        family['family'] as String: [
          for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>())
            (font['asset'] as String, font['weight'] as int? ?? 400),
        ],
    };
  }

  test('Gabarito va dentro de la app en 400 y 700', () async {
    final gabarito = (await families())['Gabarito'];
    expect(gabarito, isNotNull);
    expect(gabarito!.map((f) => f.$2), containsAll([400, 700]));
    for (final (asset, _) in gabarito) {
      expect(asset, startsWith('assets/fonts/'));
      expect(asset, endsWith('.ttf'));
    }
  });

  test('no quedan las letras del diseño anterior', () async {
    final names = (await families()).keys;
    expect(
      names.where(
        (n) => n.contains('Atkinson') || n.contains('Bricolage') || n.contains('Instrument') || n.contains('Courier'),
      ),
      isEmpty,
    );
  });

  test('ninguna letra se pide por red', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('google_fonts')));
  });
}
