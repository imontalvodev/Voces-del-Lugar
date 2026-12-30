import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la web lleva el motor del mapa de la versión que pide el paquete', () {
    final lock = File('pubspec.lock').readAsStringSync();
    final version = RegExp(r'\n  maplibre_native_ffi:\n(?:    .*\n)*?    version: "([^"]+)"').firstMatch(lock)![1]!;
    final index = File('web/index.html').readAsStringSync();
    for (final (opcion, carpeta, archivo) in [
      ('nativeFfiBaseUrl', 'ffi', 'browser.mjs'),
      ('nativeFfiRuntimeBaseUrl', 'runtime', 'maplibre_native_ffi_bg.wasm'),
    ]) {
      final ruta = 'maplibre/$version/$carpeta/';
      expect(index, contains('$opcion: "$ruta"'));
      expect(File('web/$ruta$archivo').existsSync(), isTrue);
    }
  });
}
