import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:voces/api.dart';
import 'package:voces/links.dart';
import 'package:voces/pages/story_page.dart' show enlacePublico;
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/estados.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/fondo_mapa.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/zona.dart';

/// Quien cuenta o protagoniza varias historias, con todos sus sitios.
class PersonaPage extends StatefulWidget {
  const PersonaPage({super.key, required this.id, this.conTeselas = true});

  final String id;
  final bool conTeselas;

  @override
  State<PersonaPage> createState() => _PersonaPageState();
}

class _PersonaPageState extends State<PersonaPage> {
  VocesApi? _api;
  Persona? _persona;
  bool _noEsta = false;
  bool _fallo = false;
  int _pedido = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = ApiScope.of(context);
    if (api != _api) {
      _api?.changes.removeListener(_cargar);
      _api = api;
      api.changes.addListener(_cargar);
      _cargar();
    }
  }

  @override
  void dispose() {
    _api?.changes.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    try {
      final persona = await _api!.person(widget.id);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _persona = persona;
        _noEsta = false;
        _fallo = false;
      });
    } catch (error) {
      if (!mounted || pedido != _pedido) return;
      setState(() {
        if (error is ApiException && error.status == 404) {
          _persona = null;
          _noEsta = true;
        } else {
          _fallo = true;
        }
      });
    }
  }

  void _reintentar() {
    setState(() => _fallo = false);
    _cargar();
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _enlace));
    if (mounted) mostrarNotificacion(context, 'Enlace copiado. Ya puedes pegarlo donde quieras.');
  }

  String get _enlace {
    // La misma dirección pública que las historias, con la ruta de la persona.
    return enlacePublico(widget.id).replaceFirst(storyPath(widget.id), personaPath(widget.id));
  }

  Future<void> _compartir(String nombre) async {
    try {
      await SharePlus.instance.share(ShareParams(title: nombre, subject: nombre, text: '$nombre\n$_enlace'));
    } catch (_) {
      await _copiar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final persona = _persona;
    return Scaffold(
      backgroundColor: c.superficie,
      body: SafeArea(
        child: SingleChildScrollView(
          child: MargenPagina(
            ancho: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  children: [
                    EnlaceDiscreto(
                      etiqueta: 'Volver',
                      icono: ios ? LucideIcons.chevronLeft : LucideIcons.arrowLeft,
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    if (persona != null)
                      EnlaceDiscreto(
                        etiqueta: 'Compartir',
                        icono: ios ? LucideIcons.share : LucideIcons.share2,
                        onPressed: () => _compartir(persona.nombre),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (persona != null)
                  ..._contenido(context, persona)
                else if (_noEsta)
                  const Vacio(titulo: 'No está esa persona.')
                else if (_fallo)
                  AvisoSinConexion(onRetry: _reintentar)
                else
                  const Cargando(texto: 'Abriendo la página…'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _contenido(BuildContext context, Persona persona) {
    final total = persona.historias.length;
    final parentesco = persona.parentesco;
    return [
      TituloPantalla(persona.nombre),
      if (parentesco != null && parentesco.isNotEmpty) Entradilla(parentesco),
      if (persona.fallecido) const Entradilla('Ya ha fallecido'),
      Entradilla(total == 1 ? '1 historia' : '$total historias'),
      if (total > 0) ...[
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: _Mapa(historias: persona.historias, conTeselas: widget.conTeselas),
        ),
      ],
      for (final h in persona.historias) ...[
        const SizedBox(height: 12),
        FichaHistoria.de(h, conSitio: true, onTap: () => openStory(context, h)),
      ],
    ];
  }
}

/// El mapa quieto con todos los sitios de la persona.
class _Mapa extends StatelessWidget {
  const _Mapa({required this.historias, required this.conTeselas});

  final List<StoryPin> historias;
  final bool conTeselas;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final medida = Chincheta.medida();
    final lugares = lugaresDe(historias);
    final List<LatLng> puntos = [for (final l in lugares) l.punto];
    final aproximados = [
      for (final h in historias)
        if (h.approximate) h.point,
    ];
    return SizedBox(
      height: 240,
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: FlutterMap(
                  // La cámara solo se encaja al crearse: otros sitios, otro mapa.
                  key: ValueKey(puntos.join()),
                  options: MapOptions(
                    initialCameraFit: CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints(puntos),
                      padding: const EdgeInsets.fromLTRB(40, 70, 40, 30),
                      maxZoom: aproximados.isEmpty ? 17 : 13,
                    ),
                    backgroundColor: c.fondo,
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    if (conTeselas) const FondoMapa(),
                    if (aproximados.isNotEmpty) capaZonas(context, aproximados),
                    MarkerLayer(
                      markers: [
                        for (final lugar in lugares)
                          Marker(
                            point: lugar.punto,
                            width: medida.width,
                            height: medida.height,
                            alignment: Alignment.topCenter,
                            child: Chincheta(lugar: lugar, onTap: null),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(right: 0, bottom: 0, child: AtribucionMapa()),
        ],
      ),
    );
  }
}
