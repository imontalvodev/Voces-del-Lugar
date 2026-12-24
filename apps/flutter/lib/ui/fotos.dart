import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/ui/placa.dart';

const maxFotos = 6;

const _ladoMiniatura = 96.0;
const _ladoMaximo = 2048.0;
const _calidad = 88;

/// Una foto elegida para la historia: en el móvil es un fichero; en web, los bytes.
class FotoElegida {
  const FotoElegida({required this.id, this.ruta, this.bytes});

  /// uuid v4, el mismo en cada reintento de subida.
  final String id;
  final String? ruta;
  final Uint8List? bytes;

  Future<Uint8List> leer() async => bytes ?? await XFile(ruta!).readAsBytes();
}

/// Dónde se guardan las copias.
@visibleForTesting
Future<Directory> Function() carpetaDeFotos = getApplicationDocumentsDirectory;

String _nuevoId() {
  final azar = Random.secure();
  final b = List<int>.generate(16, (_) => azar.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// La caché la borra el sistema cuando quiere: en el móvil se copia a documentos.
Future<FotoElegida> _guardar(XFile origen) async {
  final id = _nuevoId();
  if (kIsWeb) return FotoElegida(id: id, bytes: await origen.readAsBytes());
  final carpeta = Directory('${(await carpetaDeFotos()).path}/fotos');
  await carpeta.create(recursive: true);
  final ruta = '${carpeta.path}/$id.jpg';
  await origen.saveTo(ruta);
  return FotoElegida(id: id, ruta: ruta);
}

/// Borra del móvil las copias. Solo los archivos que ha creado este selector.
Future<void> borrarFotos(Iterable<FotoElegida> fotos) async {
  if (kIsWeb) return;
  for (final foto in fotos.toList()) {
    final ruta = foto.ruta;
    if (ruta == null || !RegExp(r'[/\\]fotos[/\\][0-9a-f-]{36}\.jpg$').hasMatch(ruta)) continue;
    try {
      await File(ruta).delete();
    } catch (_) {
      // Ya no está.
    }
  }
}

/// Android puede cerrar la app mientras está la cámara: las fotos se piden al volver.
Future<List<FotoElegida>> recuperarFotosPerdidas({ImagePicker? picker}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const [];
  try {
    final perdido = await (picker ?? ImagePicker()).retrieveLostData();
    return [for (final x in perdido.files ?? <XFile>[]) await _guardar(x)];
  } catch (_) {
    return const [];
  }
}

/// Las fotos de una historia: miniaturas y botones para hacer o elegir más.
class SelectorFotos extends StatefulWidget {
  const SelectorFotos({super.key, required this.fotos, required this.onCambio, this.picker});

  final List<FotoElegida> fotos;
  final ValueChanged<List<FotoElegida>> onCambio;
  final ImagePicker? picker;

  @override
  State<SelectorFotos> createState() => _SelectorFotosState();
}

class _SelectorFotosState extends State<SelectorFotos> {
  late final ImagePicker _picker = widget.picker ?? ImagePicker();
  bool _ocupado = false;
  String? _error;

  Future<void> _anadir({required bool camara}) async {
    final quedan = maxFotos - widget.fotos.length;
    if (_ocupado || quedan <= 0) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final nuevas = <FotoElegida>[];
    String? error;
    try {
      final List<XFile> elegidas;
      if (camara) {
        final foto = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: _ladoMaximo,
          maxHeight: _ladoMaximo,
          imageQuality: _calidad,
        );
        elegidas = [?foto];
      } else {
        elegidas = await _picker.pickMultiImage(
          maxWidth: _ladoMaximo,
          maxHeight: _ladoMaximo,
          imageQuality: _calidad,
          limit: quedan,
        );
      }
      // No todos los selectores respetan el límite.
      for (final x in elegidas.take(quedan)) {
        nuevas.add(await _guardar(x));
      }
    } on PlatformException catch (e) {
      error = e.code == 'camera_access_denied'
          ? 'No tenemos permiso para usar la cámara. Actívalo en los ajustes del móvil o elige una foto.'
          : _fallo(camara);
    } catch (_) {
      error = _fallo(camara);
    }
    if (!mounted) {
      await borrarFotos(nuevas);
      return;
    }
    setState(() {
      _ocupado = false;
      _error = error;
    });
    if (nuevas.isNotEmpty) widget.onCambio([...widget.fotos, ...nuevas]);
  }

  String _fallo(bool camara) => camara
      ? 'No se ha podido hacer la foto. Inténtalo otra vez.'
      : 'No se han podido añadir las fotos. Inténtalo otra vez.';

  void _quitar(FotoElegida foto) {
    setState(() => _error = null);
    widget.onCambio([
      for (final f in widget.fotos)
        if (f.id != foto.id) f,
    ]);
    unawaited(borrarFotos([foto]));
  }

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final plataforma = Theme.of(context).platform;
    final conCamara = !kIsWeb && (plataforma == TargetPlatform.android || plataforma == TargetPlatform.iOS);
    final apoyo = letra.bodySmall!.copyWith(color: c.piedra);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: 'Fotos',
            children: [
              TextSpan(
                text: ' (opcional)',
                style: TextStyle(fontWeight: FontWeight.w400, color: c.piedra),
              ),
            ],
          ),
          style: letra.bodyMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3),
        ),
        const SizedBox(height: 6),
        Text('Una foto de entonces, o de una foto en papel. Hasta $maxFotos.', style: apoyo),
        if (widget.fotos.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final (i, foto) in widget.fotos.indexed) _miniatura(context, foto, i + 1)],
          ),
        ],
        const SizedBox(height: 8),
        Text('Que salga gente está bien si te dan permiso. Evita documentos, matrículas y niños.', style: apoyo),
        const SizedBox(height: 10),
        if (widget.fotos.length >= maxFotos)
          Text(
            'Ya tienes $maxFotos fotos, que es el máximo. Quita una para añadir otra.',
            style: letra.bodySmall!.copyWith(fontWeight: FontWeight.w700),
          )
        else ...[
          if (conCamara) ...[
            BotonPlaca(
              etiqueta: 'Hacer una foto',
              icono: LucideIcons.camera,
              variante: VarianteBoton.secundario,
              tamano: TamanoBoton.medio,
              expandir: true,
              onPressed: _ocupado ? null : () => _anadir(camara: true),
            ),
            const SizedBox(height: 10),
          ],
          BotonPlaca(
            etiqueta: 'Elegir fotos',
            icono: LucideIcons.image,
            variante: VarianteBoton.secundario,
            tamano: TamanoBoton.medio,
            expandir: true,
            onPressed: _ocupado ? null : () => _anadir(camara: false),
          ),
        ],
        if (_error != null) ...[const SizedBox(height: 10), MensajeError(_error!)],
      ],
    );
  }

  Widget _miniatura(BuildContext context, FotoElegida foto, int numero) {
    final c = VdlColors.of(context);
    final ancho = (_ladoMiniatura * MediaQuery.devicePixelRatioOf(context)).round();
    final ImageProvider imagen = foto.bytes != null ? MemoryImage(foto.bytes!) : FileImage(File(foto.ruta!));
    return SizedBox.square(
      key: ValueKey(foto.id),
      dimension: _ladoMiniatura,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: c.filete,
                child: Image(
                  image: ResizeImage(imagen, width: ancho),
                  fit: BoxFit.cover,
                  semanticLabel: 'Foto $numero',
                  errorBuilder: (_, _, _) => Icon(LucideIcons.imageOff, color: c.piedra),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: BotonCuadrado(
              etiqueta: 'Quitar la foto $numero',
              icono: LucideIcons.x,
              onPressed: () => _quitar(foto),
            ),
          ),
        ],
      ),
    );
  }
}
