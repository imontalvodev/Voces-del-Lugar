import 'dart:math';

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import 'avisos.dart';
import 'placa.dart';

/// Con ratón también se arrastra: si no, en el ordenador no se pasa de foto.
Widget _arrastrable(BuildContext context, Widget child) => ScrollConfiguration(
  behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
  child: child,
);

/// Fotos de una historia: una ocupa el ancho, varias van en fila. Al tocar se ven a pantalla completa.
class Galeria extends StatelessWidget {
  const Galeria({super.key, required this.fotos, required this.titulo, this.cabeceras = const {}, this.onQuitar});

  final List<Foto> fotos;
  final String titulo;
  final Map<String, String> cabeceras;
  final Future<void> Function(Foto)? onQuitar;

  @override
  Widget build(BuildContext context) {
    if (fotos.isEmpty) return const SizedBox.shrink();
    if (fotos.length == 1) {
      return LayoutBuilder(
        builder: (context, limites) => _miniatura(context, 0, limites.maxWidth, min(320, limites.maxWidth * 3 / 4)),
      );
    }
    return SizedBox(
      height: 200,
      child: _arrastrable(
        context,
        ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: fotos.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => _miniatura(context, i, 260, 200),
        ),
      ),
    );
  }

  Widget _miniatura(BuildContext context, int i, double ancho, double alto) {
    return PlacaPulsable(
      etiqueta: 'Foto ${i + 1} de ${fotos.length} de «$titulo»',
      radio: 12,
      hunde: false,
      onPressed: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => _Visor(fotos: fotos, inicial: i, cabeceras: cabeceras, onQuitar: onQuitar),
        ),
      ),
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            key: ValueKey('foto-${fotos[i].id}'),
            width: ancho,
            height: alto,
            child: _Imagen(key: ValueKey(fotos[i].url), url: fotos[i].url, cabeceras: cabeceras, ajuste: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}

class _Imagen extends StatefulWidget {
  const _Imagen({super.key, required this.url, required this.cabeceras, required this.ajuste, this.oscuro = false});

  final String url;
  final Map<String, String> cabeceras;
  final BoxFit ajuste;
  final bool oscuro;

  @override
  State<_Imagen> createState() => _ImagenState();
}

class _ImagenState extends State<_Imagen> {
  int _intento = 0;

  Future<void> _reintentar(ImageProvider imagen) async {
    await imagen.evict();
    if (mounted) setState(() => _intento++);
  }

  @override
  Widget build(BuildContext context) {
    final imagen = NetworkImage(widget.url, headers: widget.cabeceras);
    final hueco = widget.oscuro ? Colors.white12 : Theme.of(context).colorScheme.surfaceContainerHighest;
    final texto = widget.oscuro ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return Image(
      key: ValueKey(_intento),
      image: imagen,
      fit: widget.ajuste,
      width: double.infinity,
      height: double.infinity,
      frameBuilder: (context, child, frame, sincrono) =>
          frame != null || sincrono ? child : ColoredBox(color: hueco, child: const SizedBox.expand()),
      errorBuilder: (context, error, pila) => ColoredBox(
        color: hueco,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No se pudo cargar la foto',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: texto),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: texto, minimumSize: const Size(48, 48)),
                  onPressed: () => _reintentar(imagen),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Visor extends StatefulWidget {
  const _Visor({required this.fotos, required this.inicial, required this.cabeceras, this.onQuitar});

  final List<Foto> fotos;
  final int inicial;
  final Map<String, String> cabeceras;
  final Future<void> Function(Foto)? onQuitar;

  @override
  State<_Visor> createState() => _VisorState();
}

class _VisorState extends State<_Visor> {
  late final _paginas = PageController(initialPage: widget.inicial);
  final _zoom = TransformationController();
  late int _actual = widget.inicial;
  bool _ampliada = false;
  bool _quitando = false;

  @override
  void dispose() {
    _paginas.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _pasar(int cuanto) {
    final i = _actual + cuanto;
    if (i < 0 || i >= widget.fotos.length) return;
    setState(() => _ampliada = false);
    if (MediaQuery.disableAnimationsOf(context)) return _paginas.jumpToPage(i);
    _paginas.animateToPage(i, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  Widget _flecha(String etiqueta, IconData icono, int cuanto) {
    final i = _actual + cuanto;
    return IconButton(
      tooltip: etiqueta,
      color: Colors.white,
      disabledColor: Colors.white38,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(icono),
      onPressed: i < 0 || i >= widget.fotos.length ? null : () => _pasar(cuanto),
    );
  }

  Future<void> _quitar() async {
    final foto = widget.fotos[_actual];
    final si = await confirmar(
      context,
      titulo: '¿Quitar esta foto?',
      mensaje: 'Dejará de verse en la historia. No se puede deshacer.',
      si: 'Sí, quitar la foto',
      peligro: true,
    );
    if (!si || !mounted) return;
    setState(() => _quitando = true);
    try {
      await widget.onQuitar!(foto);
      if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _quitando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _pasar(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _pasar(1),
          const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Cerrar',
                        color: Colors.white,
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      if (widget.fotos.length > 1) _flecha('Foto anterior', Icons.chevron_left, -1),
                      Expanded(
                        child: Text(
                          '${_actual + 1} de ${widget.fotos.length}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      if (widget.fotos.length > 1) _flecha('Foto siguiente', Icons.chevron_right, 1),
                      const SizedBox(width: 48),
                    ],
                  ),
                  Expanded(
                    child: _arrastrable(
                      context,
                      PageView.builder(
                        controller: _paginas,
                        physics: _ampliada ? const NeverScrollableScrollPhysics() : null,
                        itemCount: widget.fotos.length,
                        onPageChanged: (i) => setState(() {
                          _actual = i;
                          _zoom.value = Matrix4.identity();
                        }),
                        itemBuilder: (context, i) => InteractiveViewer(
                          transformationController: i == _actual ? _zoom : null,
                          maxScale: 4,
                          onInteractionEnd: (_) => setState(() => _ampliada = _zoom.value.getMaxScaleOnAxis() > 1.01),
                          child: _Imagen(
                            key: ValueKey(widget.fotos[i].url),
                            url: widget.fotos[i].url,
                            cabeceras: widget.cabeceras,
                            ajuste: BoxFit.contain,
                            oscuro: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.onQuitar != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(48, 48)),
                      onPressed: _quitando ? null : _quitar,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Quitar foto'),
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
