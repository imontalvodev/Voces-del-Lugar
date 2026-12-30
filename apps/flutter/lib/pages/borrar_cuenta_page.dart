import 'package:flutter/material.dart';
import 'package:voces/api.dart';
import 'package:voces/avisos_push.dart';
import 'package:voces/borrador.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/placa.dart';

/// Borrar la cuenta. Al acabar vuelve atrás con `true`.
class BorrarCuentaPage extends StatefulWidget {
  const BorrarCuentaPage({super.key, required this.api});

  final VocesApi api;

  @override
  State<BorrarCuentaPage> createState() => _BorrarCuentaPageState();
}

class _BorrarCuentaPageState extends State<BorrarCuentaPage> {
  final _clave = TextEditingController();
  bool _conservar = false;
  bool _ocupado = false;
  String? _errorClave;
  String? _error;

  @override
  void dispose() {
    _clave.dispose();
    super.dispose();
  }

  Future<void> _borrar() async {
    if (_ocupado) return;
    final clave = _clave.text;
    setState(() {
      _error = null;
      _errorClave = clave.isEmpty ? 'Escribe tu contraseña.' : null;
    });
    if (_errorClave != null) return;
    final seguro = await confirmar(
      context,
      titulo: '¿Borrar tu cuenta?',
      mensaje: 'No se puede deshacer.',
      si: 'Borrar mi cuenta',
      peligro: true,
    );
    if (!seguro || !mounted) return;
    setState(() => _ocupado = true);
    try {
      await widget.api.deleteAccount(clave, keepStories: _conservar);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _error = e.message;
        });
      }
      return;
    } catch (_) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _error = 'No hay conexión. Revisa el wifi o los datos y vuelve a intentarlo.';
        });
      }
      return;
    }
    // La cuenta ya no existe: un fallo al limpiar el móvil no cambia eso.
    try {
      await AvisosPush.instancia?.alSalir();
    } catch (_) {}
    try {
      await Borrador.olvidar();
    } catch (_) {}
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_ocupado,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            child: MargenPagina(
              ancho: 560,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EnlaceDiscreto(etiqueta: 'Volver', onPressed: _ocupado ? null : () => Navigator.pop(context, false)),
                  const SizedBox(height: 18),
                  Tarjeta(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const TituloPantalla('Borrar mi cuenta'),
                        const Entradilla(
                          'Se borran tu cuenta y tus datos. No se puede deshacer. Elige qué pasa con lo que has contado.',
                        ),
                        const SizedBox(height: 20),
                        OpcionLicencia(
                          elegida: !_conservar,
                          titulo: 'Borrar también mis historias',
                          descripcion: 'Desaparecen del mapa junto con tu cuenta.',
                          onSelected: _ocupado ? null : () => setState(() => _conservar = false),
                        ),
                        const SizedBox(height: 10),
                        OpcionLicencia(
                          elegida: _conservar,
                          titulo: 'Dejar las publicadas sin mi nombre',
                          descripcion: 'Siguen en el mapa, pero ya no dirán que las contaste tú. Los nombres escritos dentro del texto no cambian.',
                          onSelected: _ocupado ? null : () => setState(() => _conservar = true),
                        ),
                        const SizedBox(height: 20),
                        if (_error != null) ...[
                          Aviso(tono: TonoAviso.error, titulo: 'No se ha podido', texto: _error),
                          const SizedBox(height: 14),
                        ],
                        CampoTexto(
                          etiqueta: 'Tu contraseña',
                          controller: _clave,
                          ocultar: true,
                          error: _errorClave,
                          habilitado: !_ocupado,
                          autorrelleno: const [AutofillHints.password],
                          accion: TextInputAction.done,
                          mayusculas: TextCapitalization.none,
                          onSubmitted: (_) => _borrar(),
                        ),
                        const SizedBox(height: 18),
                        BotonPlaca(
                          etiqueta: 'Borrar mi cuenta',
                          variante: VarianteBoton.peligro,
                          cargando: _ocupado ? 'Borrando la cuenta…' : null,
                          expandir: true,
                          onPressed: _borrar,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
