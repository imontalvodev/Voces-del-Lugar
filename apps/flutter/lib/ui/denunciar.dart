import 'package:flutter/material.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/ui/placa.dart';

const _motivos = [
  ('family', 'Habla de mí o de mi familia y quiero que se quite', 'Sales tú o alguien de tu familia.'),
  ('personal_data', 'Da datos privados de alguien', 'Direcciones, teléfonos, salud u otros datos.'),
  ('offensive', 'Insulta o ataca a alguien', 'Ofende a una persona o a un grupo.'),
  ('false', 'No es verdad', 'Lo que cuenta no ocurrió así.'),
  ('spam', 'Es publicidad', 'Quiere vender o anunciar algo.'),
  ('other', 'Otra cosa', 'Explícalo debajo si quieres.'),
];

Future<({String motivo, String? detalle})?> pedirDenuncia(BuildContext context) {
  return showDialog<({String motivo, String? detalle})>(
    context: context,
    barrierColor: VdlColors.of(context).scrim,
    animationStyle: MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null,
    builder: (_) => const _Denuncia(),
  );
}

class _Denuncia extends StatefulWidget {
  const _Denuncia();

  @override
  State<_Denuncia> createState() => _DenunciaState();
}

class _DenunciaState extends State<_Denuncia> {
  final _detalle = TextEditingController();
  String? _motivo;
  String? _error;

  @override
  void dispose() {
    _detalle.dispose();
    super.dispose();
  }

  void _enviar() {
    final motivo = _motivo;
    if (motivo == null) {
      setState(() => _error = 'Elige qué pasa antes de enviar.');
      return;
    }
    final detalle = _detalle.text.trim();
    Navigator.pop(context, (motivo: motivo, detalle: detalle.isEmpty ? null : detalle));
  }

  @override
  Widget build(BuildContext context) {
    return DialogoVdl(
      titulo: '¿Qué pasa con esta historia?',
      acciones: [
        BotonPlaca(etiqueta: 'Enviar', expandir: true, onPressed: _enviar),
        BotonPlaca(
          etiqueta: 'Cancelar',
          variante: VarianteBoton.secundario,
          expandir: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (valor, titulo, descripcion) in _motivos) ...[
            OpcionLicencia(
              elegida: _motivo == valor,
              titulo: titulo,
              descripcion: descripcion,
              onSelected: () => setState(() {
                _motivo = valor;
                _error = null;
              }),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          CampoTexto(etiqueta: 'Cuéntanos más', controller: _detalle, opcional: true, lineas: 3, maximo: 1000),
          if (_error != null) ...[const SizedBox(height: 12), MensajeError(_error!)],
        ],
      ),
    );
  }
}
