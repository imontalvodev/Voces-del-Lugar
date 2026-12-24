import 'package:flutter/material.dart';
import 'package:voces/api.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/placa.dart';

/// Recuperar la contraseña con un código enviado por email. Si sale bien,
/// la sesión queda abierta y vuelve atrás con `true`.
class RecuperarPage extends StatefulWidget {
  const RecuperarPage({super.key, required this.api, this.email = ''});

  final VocesApi api;
  final String email;

  @override
  State<RecuperarPage> createState() => _RecuperarPageState();
}

class _RecuperarPageState extends State<RecuperarPage> {
  late final _email = TextEditingController(text: widget.email);
  final _codigo = TextEditingController();
  final _clave = TextEditingController();
  final _focoCodigo = FocusNode();
  String? _enviadoA;
  bool _reenviado = false;
  bool _ocupado = false;
  String? _errorEmail;
  String? _errorCodigo;
  String? _errorClave;
  String? _error;

  @override
  void dispose() {
    for (final c in [_email, _codigo, _clave]) {
      c.dispose();
    }
    _focoCodigo.dispose();
    super.dispose();
  }

  Future<void> _intentar(Future<void> Function() accion) async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await accion();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'No hay conexión. Revisa el wifi o los datos y vuelve a intentarlo.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _pedirCodigo() async {
    if (_ocupado) return;
    final reenvio = _enviadoA != null;
    final email = _enviadoA ?? _email.text.trim();
    setState(() {
      _errorEmail = !email.contains('@') ? 'Escribe un email, por ejemplo: nombre@correo.es.' : null;
      _reenviado = false;
    });
    if (_errorEmail != null) return;
    await _intentar(() async {
      await widget.api.forgotPassword(email);
      if (!mounted) return;
      setState(() {
        _enviadoA = email;
        _reenviado = reenvio;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focoCodigo.requestFocus();
      });
    });
  }

  Future<void> _cambiarClave() async {
    if (_ocupado) return;
    final codigo = _codigo.text.trim();
    final clave = _clave.text;
    setState(() {
      _errorCodigo = codigo.isEmpty ? 'Escribe el código que te ha llegado por email.' : null;
      _errorClave = clave.length < 8 ? 'Tiene ${clave.length} caracteres. Necesita al menos 8.' : null;
    });
    if (_errorCodigo != null || _errorClave != null) return;
    await _intentar(() async {
      try {
        await widget.api.resetPassword(_enviadoA!, codigo, clave);
        if (mounted) Navigator.pop(context, true);
      } on ContrasenaCambiada catch (e) {
        if (!mounted) return;
        mostrarNotificacion(context, e.message);
        Navigator.pop(context, false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final estilo = letra.bodyMedium!.copyWith(fontSize: 17, color: c.piedra);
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
                  if (tamano(context) != Vdl.amplio) ...[const SizedBox(height: 8), const Marca(pequena: true)],
                  const SizedBox(height: 18),
                  Tarjeta(
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const TituloPantalla('Recuperar la contraseña'),
                          const SizedBox(height: 8),
                          if (_enviadoA == null)
                            Text('Escribe el email de tu cuenta y te enviamos un código.', style: estilo)
                          else
                            Semantics(
                              container: true,
                              liveRegion: true,
                              child: Text(
                                '${_reenviado ? 'Código enviado otra vez. ' : ''}'
                                'Te hemos enviado un código a $_enviadoA si tiene cuenta. Dura 30 minutos.',
                                style: estilo,
                              ),
                            ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Aviso(tono: TonoAviso.error, titulo: 'No se ha podido', texto: _error),
                          ],
                          const SizedBox(height: 20),
                          if (_enviadoA == null) ...[
                            CampoTexto(
                              key: const ValueKey('email'),
                              etiqueta: 'Email',
                              controller: _email,
                              error: _errorEmail,
                              teclado: TextInputType.emailAddress,
                              autorrelleno: const [AutofillHints.email],
                              mayusculas: TextCapitalization.none,
                              accion: TextInputAction.done,
                              onSubmitted: (_) => _pedirCodigo(),
                            ),
                            const SizedBox(height: 18),
                            BotonPlaca(
                              etiqueta: 'Enviar el código',
                              cargando: _ocupado ? 'Enviando…' : null,
                              expandir: true,
                              onPressed: _pedirCodigo,
                            ),
                          ] else ...[
                            CampoTexto(
                              key: const ValueKey('codigo'),
                              etiqueta: 'Código',
                              controller: _codigo,
                              focusNode: _focoCodigo,
                              error: _errorCodigo,
                              autorrelleno: const [AutofillHints.oneTimeCode],
                              mayusculas: TextCapitalization.none,
                              accion: TextInputAction.next,
                            ),
                            const SizedBox(height: 18),
                            CampoTexto(
                              key: const ValueKey('clave'),
                              etiqueta: 'Contraseña nueva',
                              controller: _clave,
                              ocultar: true,
                              ayuda: 'Al menos 8 caracteres.',
                              error: _errorClave,
                              autorrelleno: const [AutofillHints.newPassword],
                              accion: TextInputAction.done,
                              onSubmitted: (_) => _cambiarClave(),
                            ),
                            const SizedBox(height: 18),
                            BotonPlaca(
                              etiqueta: 'Cambiar la contraseña',
                              cargando: _ocupado ? 'Un momento…' : null,
                              expandir: true,
                              onPressed: _cambiarClave,
                            ),
                            const SizedBox(height: 18),
                            Center(
                              child: EnlaceDiscreto(
                                etiqueta: 'Enviar otro código',
                                onPressed: _ocupado ? null : _pedirCodigo,
                              ),
                            ),
                          ],
                        ],
                      ),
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
