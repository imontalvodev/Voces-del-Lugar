import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/fotos.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

XFile _foto() => XFile.fromData(_png);

class _Picker extends Fake implements ImagePicker {
  List<XFile> galeria = [_foto(), _foto()];
  PlatformException? fallo;
  int? limite;
  ImageSource? origen;

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    if (fallo != null) throw fallo!;
    limite = limit;
    return galeria;
  }

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    if (fallo != null) throw fallo!;
    origen = source;
    return _foto();
  }

  @override
  Future<LostDataResponse> retrieveLostData() async => LostDataResponse(file: _foto(), files: [_foto()]);
}

void main() {
  late Directory carpeta;

  setUp(() {
    carpeta = Directory.systemTemp.createTempSync('fotos');
    carpetaDeFotos = () async => carpeta;
  });
  tearDown(() => carpeta.deleteSync(recursive: true));

  var fotos = <FotoElegida>[];

  Future<void> montar(
    WidgetTester tester,
    _Picker picker, {
    List<FotoElegida> iniciales = const [],
    TargetPlatform plataforma = TargetPlatform.android,
    double escala = 1,
  }) async {
    fotos = [...iniciales];
    await tester.pumpWidget(
      MaterialApp(
        theme: vdlTheme(VdlColors.claro, Brightness.light).copyWith(platform: plataforma),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (_, setState) =>
                      SelectorFotos(fotos: fotos, picker: picker, onCambio: (f) => setState(() => fotos = f)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // La copia a disco es real: hay que salir del reloj de mentira.
  Future<void> pulsar(WidgetTester tester, Finder donde) async {
    await tester.ensureVisible(donde);
    await tester.tap(donde);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  List<FotoElegida> llenas(int n) => [for (var i = 0; i < n; i++) FotoElegida(id: '$i', bytes: _png)];

  testWidgets('elegir dos añade dos miniaturas copiadas', (tester) async {
    final picker = _Picker();
    await montar(tester, picker);
    await pulsar(tester, find.text('Elegir fotos'));

    expect(picker.limite, maxFotos);
    expect(find.byType(Image), findsNWidgets(2));
    expect(fotos.map((f) => f.id).toSet(), hasLength(2));
    for (final f in fotos) {
      expect(f.ruta, '${carpeta.path}/fotos/${f.id}.jpg');
      expect(File(f.ruta!).readAsBytesSync(), _png);
    }
  });

  testWidgets('quitar una foto la saca de la lista y borra su fichero', (tester) async {
    await montar(tester, _Picker());
    await pulsar(tester, find.text('Elegir fotos'));
    final [primera, segunda] = fotos;

    await pulsar(tester, find.byTooltip('Quitar la foto 1'));

    expect(fotos.single.id, segunda.id);
    expect(find.byType(Image), findsOneWidget);
    expect(File(primera.ruta!).existsSync(), isFalse);
    expect(File(segunda.ruta!).existsSync(), isTrue);
  });

  testWidgets('pide solo las que faltan y no pasa del máximo', (tester) async {
    final picker = _Picker();
    await montar(tester, picker, iniciales: llenas(5));
    await pulsar(tester, find.text('Elegir fotos'));

    expect(picker.limite, 1);
    expect(fotos, hasLength(maxFotos));
  });

  testWidgets('con seis se esconden los botones y lo explica', (tester) async {
    await montar(tester, _Picker(), iniciales: llenas(maxFotos));

    expect(find.text('Elegir fotos'), findsNothing);
    expect(find.text('Hacer una foto'), findsNothing);
    expect(find.textContaining('que es el máximo'), findsOneWidget);
  });

  testWidgets('si el selector falla, lo dice y deja volver a intentarlo', (tester) async {
    final picker = _Picker()..fallo = PlatformException(code: 'roto');
    await montar(tester, picker);
    await pulsar(tester, find.text('Elegir fotos'));

    expect(find.text('No se han podido añadir las fotos. Inténtalo otra vez.'), findsOneWidget);
    expect(fotos, isEmpty);

    picker.fallo = null;
    await pulsar(tester, find.text('Elegir fotos'));
    expect(find.textContaining('No se han podido'), findsNothing);
    expect(fotos, hasLength(2));
  });

  testWidgets('sin permiso de cámara, explica cómo darlo', (tester) async {
    await montar(tester, _Picker()..fallo = PlatformException(code: 'camera_access_denied'));
    await pulsar(tester, find.text('Hacer una foto'));

    expect(find.textContaining('No tenemos permiso para usar la cámara'), findsOneWidget);
  });

  testWidgets('en Android la cámara añade una foto', (tester) async {
    final picker = _Picker();
    await montar(tester, picker);
    await pulsar(tester, find.text('Hacer una foto'));

    expect(picker.origen, ImageSource.camera);
    expect(fotos, hasLength(1));
  });

  testWidgets('en el ordenador no hay botón de cámara', (tester) async {
    await montar(tester, _Picker(), plataforma: TargetPlatform.linux);

    expect(find.text('Hacer una foto'), findsNothing);
    expect(find.text('Elegir fotos'), findsOneWidget);
  });

  for (final n in [2, maxFotos]) {
    testWidgets('a 320 px y letra doble no desborda con $n fotos', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await montar(tester, _Picker(), iniciales: llenas(n), escala: 2);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  }

  test('recupera las fotos perdidas y luego se pueden borrar', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final recuperadas = await recuperarFotosPerdidas(picker: _Picker());

    expect(await recuperadas.single.leer(), _png);
    await borrarFotos(recuperadas);
    expect(File(recuperadas.single.ruta!).existsSync(), isFalse);
  });
}
