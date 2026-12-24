import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/api.dart';
import 'package:voces/links.dart';
import 'package:voces/locate.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/buscador.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/estados.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/fondo_mapa.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/permiso.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/zona.dart';

/// Sin centro guardado ni ubicación, el mapa enseña España entera.
const _inicioPorDefecto = (centro: LatLng(40.2, -3.7), zoom: 6.0);

const _zoomMaximo = 18.5;

/// Ancho del panel de escritorio más su margen.
const _panel = 416.0;

/// El zoom a cuartos: las chinchetas solo se recalculan al cambiar de paso.
double _paso(double zoom) => (zoom * 4).round() / 4;

enum _Epoca {
  antes40('Antes de 1940'),
  cuarenta('Años 40 y 50'),
  sesenta('Años 60 y 70'),
  ochenta('Años 80 y 90'),
  dosmil('Desde 2000'),
  sinFecha('Sin fecha');

  const _Epoca(this.nombre);

  final String nombre;

  static _Epoca de(int? year) => switch (year) {
    null => sinFecha,
    < 1940 => antes40,
    < 1960 => cuarenta,
    < 1980 => sesenta,
    < 2000 => ochenta,
    _ => dosmil,
  };
}

class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.api,
    required this.onLeaveStory,
    required this.onCuenta,
    this.locate = deviceLocation,
    this.permiso = locationPermission,
    this.abrirAjustes = openLocationSettings,
    this.conTeselas = true,
  });

  final VocesApi api;

  /// Sin punto, «Contar» empieza sin sitio marcado.
  final void Function(LatLng? point, [String? placeName, bool aproximado]) onLeaveStory;
  final VoidCallback onCuenta;
  final Future<LatLng?> Function({bool ask}) locate;
  final Future<String> Function() permiso;
  final Future<void> Function() abrirAjustes;

  /// En los tests no se piden teselas a la red.
  final bool conTeselas;

  @override
  State<MapPage> createState() => MapPageState();
}

class MapPageState extends State<MapPage> with TickerProviderStateMixin, WidgetsBindingObserver {
  bool _teclado = false;

  final _map = MapController();
  final _hojaKey = GlobalKey();
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  VoidCallback? _flightStep;
  Timer? _debounce;
  List<StoryPin> _stories = [];
  String? _categoria;
  _Epoca? _epoca;
  String? _lugarId;

  /// Sitios de un grupo que no se puede separar, mientras se ve su lista.
  Set<String>? _grupo;
  LatLng? _pin;
  bool _lista = false;
  bool _ready = false;
  bool _cargando = true;
  bool _sinConexion = false;
  bool _sinUbicacion = false;
  bool _localizando = false;
  int _reloadTicket = 0;
  ({LatLng centro, double zoom})? _inicio;
  double? _zoomPaso;

  (List<StoryPin>, String?, _Epoca?)? _claveLugares;
  List<StoryPin> _filtradas = [];
  List<Lugar> _lugaresFiltrados = [];
  (List<StoryPin>, String?, _Epoca?, String?, TextScaler, double)? _claveMarcas;
  List<Marker> _marcas = [];

  /// Cuenta los movimientos de quien mira: si se mueve mientras se espera la
  /// posición, no se le arrastra.
  int _moves = 0;

  /// El sitio elegido se guarda para que su hoja siga aunque salga de la pantalla.
  Lugar? _guardado;
  LatLng? _punto;

  /// Valor de [_moves] al pedir un sitio sin cargar, para recentrarlo al llegar.
  int? _porCentrar;
  bool _pidieronLugar = false;
  bool _sinMedida = false;

  /// Lo más que se pide de una vez.
  static const _limite = 1000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.api.changes.addListener(reload);
    _cargarInicio();
  }

  /// Con el teclado abierto solo queda sitio para el buscador y lo que encuentra.
  @override
  void didChangeMetrics() {
    final teclado = View.of(context).viewInsets.bottom > 0;
    if (teclado != _teclado) setState(() => _teclado = teclado);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.api.changes.removeListener(reload);
    _debounce?.cancel();
    _flight.dispose();
    _hojaAbierta.dispose();
    super.dispose();
  }

  Future<void> _cargarInicio() async {
    var inicio = _inicioPorDefecto;
    try {
      final prefs = await SharedPreferences.getInstance();
      final guardado = prefs.getStringList('mapa_centro');
      if (guardado != null && guardado.length == 3) {
        inicio = (
          centro: LatLng(double.parse(guardado[0]), double.parse(guardado[1])),
          zoom: double.parse(guardado[2]),
        );
      }
    } catch (_) {}
    // «Ver en el mapa» puede haber fijado ya dónde empezar.
    if (mounted) setState(() => _inicio ??= inicio);
  }

  Future<void> _guardarCentro() async {
    if (!_ready) return;
    final camara = _map.camera;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('mapa_centro', [
        '${camara.center.latitude}',
        '${camara.center.longitude}',
        '${camara.zoom}',
      ]);
    } catch (_) {}
  }

  /// Abre el mapa en un lugar con sus historias («Ver en el mapa»).
  void mostrarLugar(String lugarId, LatLng punto) {
    _moves++;
    // Una respuesta de antes de pedirlo no debe cerrarlo.
    _reloadTicket++;
    _pidieronLugar = true;
    setState(() {
      // Un filtro puesto podría esconder justo el sitio que se pide.
      _categoria = null;
      _epoca = null;
      _lugarId = lugarId;
      _punto = punto;
      _guardado = _lugares.where((l) => l.id == lugarId).firstOrNull;
      _porCentrar = _guardado == null ? _moves : null;
      _grupo = null;
      _pin = null;
      _lista = false;
    });
    final zoom = _aproximado(_guardado) ? 13.0 : 16.0;
    if (_ready) {
      _irASitio(punto, zoom);
    } else {
      setState(() => _inicio = (centro: punto, zoom: zoom));
    }
  }

  bool _aproximado(Lugar? lugar) => lugar?.historias.any((h) => h.approximate) ?? false;

  bool _delTipo(StoryPin s) => _categoria == null || s.category == _categoria;

  bool _pasa(StoryPin s) => _delTipo(s) && (_epoca == null || _Epoca.de(s.decade) == _epoca);

  List<Lugar> get _lugares {
    final clave = (_stories, _categoria, _epoca);
    if (clave != _claveLugares) {
      _claveLugares = clave;
      _filtradas = _categoria == null && _epoca == null ? _stories : _stories.where(_pasa).toList();
      _lugaresFiltrados = lugaresDe(_filtradas);
    }
    return _lugaresFiltrados;
  }

  Lugar? get _lugar {
    final id = _lugarId;
    if (id == null) return null;
    return _lugares.where((l) => l.id == id).firstOrNull ?? (_guardado?.id == id ? _guardado : null);
  }

  Future<void> reload() async {
    if (!_ready || !mounted) return;
    final camara = _map.camera;
    final medida = camara.nonRotatedSize;
    // Sin componer todavía, el recuadro sale invertido y la API lo rechaza.
    _sinMedida = !(medida.width.isFinite && medida.height.isFinite && medida.width > 0 && medida.height > 0);
    if (_sinMedida) return;
    final ticket = ++_reloadTicket;
    var pedido = false;
    try {
      final bounds = camara.visibleBounds;
      if (bounds.south >= bounds.north) {
        _sinMedida = true;
        return;
      }
      pedido = true;
      // Muy alejado, el recuadro puede dar la vuelta al mundo: entonces se pide entero.
      final wraps = bounds.west >= bounds.east || bounds.east - bounds.west >= 360;
      final stories = await widget.api.mapStories(
        wraps ? -180 : bounds.west,
        bounds.south,
        wraps ? 180 : bounds.east,
        bounds.north,
        limit: _limite,
      );
      if (!mounted || ticket != _reloadTicket) return;
      final faltaba = _lugar == null;
      setState(() {
        _stories = stories;
        _sinConexion = false;
        final id = _lugarId;
        if (id == null) return;
        final suyas = stories.where((s) => s.placeId == id && _pasa(s)).toList();
        final punto = _punto;
        if (suyas.isNotEmpty) {
          _guardado = lugaresDe(suyas).first;
        } else if (punto != null &&
            // Una respuesta recortada no demuestra que se haya retirado.
            stories.length < _limite &&
            punto.latitude >= bounds.south &&
            punto.latitude <= bounds.north &&
            (wraps || (punto.longitude >= bounds.west && punto.longitude <= bounds.east))) {
          _lugarId = null;
        }
      });
      final lugar = _lugar;
      if (faltaba && lugar != null && _porCentrar == _moves) {
        _porCentrar = null;
        // La hoja crece al llegar las historias y taparía la chincheta.
        _irASitio(lugar.punto, _aproximado(lugar) ? 13 : 16);
      }
    } catch (_) {
      if (mounted && ticket == _reloadTicket) setState(() => _sinConexion = true);
    } finally {
      if (pedido && mounted && ticket == _reloadTicket) setState(() => _cargando = false);
    }
  }

  void _scheduleReload() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), () {
      reload();
      _guardarCentro();
    });
  }

  void _goToPlace(PlaceHit hit) {
    _moves++;
    setState(() {
      _lugarId = null;
      _pin = null;
      _grupo = null;
      _lista = false;
      _sinUbicacion = false;
    });
    _flyTo(hit.point, hit.isSettlement ? 14 : 16);
  }

  /// Al abrir, si ya hay permiso, el mapa empieza donde está quien mira.
  Future<void> _startNearUser() async {
    if (await widget.permiso() case 'whileInUse' || 'always') {
      if (_pidieronLugar || _lugarId != null) return;
      final moves = _moves;
      final point = await widget.locate(ask: false);
      if (!mounted || point == null || moves != _moves) return;
      _flyTo(point, 14);
    }
  }

  /// «Aquí»: la ubicación se pide al pulsar, nunca al abrir la app, y antes
  /// una pantalla propia explica para qué.
  Future<void> _aqui() async {
    if (_localizando) return;
    final estado = await widget.permiso();
    if (!mounted) return;
    if (estado == 'whileInUse' || estado == 'always') return _localizar(pedir: false);
    if (estado == 'deniedForever' || estado == 'unableToDetermine') {
      setState(() => _sinUbicacion = true);
      return;
    }
    if (!kIsWeb) {
      final seguir = await explicarPermiso(
        context,
        icono: LucideIcons.mapPin,
        titulo: 'Para llevarte a donde estás',
        texto: 'Basta con saber más o menos dónde estás. Ahora tu móvil te lo preguntará.',
      );
      if (!seguir || !mounted) return;
    }
    await _localizar(pedir: true);
  }

  Future<void> _localizar({required bool pedir}) async {
    setState(() => _localizando = true);
    final moves = ++_moves;
    LatLng? point;
    try {
      // Si nadie contesta al aviso, el botón no se queda esperando.
      point = await widget.locate(ask: pedir).timeout(const Duration(seconds: 20), onTimeout: () => null);
    } finally {
      if (mounted) setState(() => _localizando = false);
    }
    if (!mounted) return;
    if (point == null) {
      setState(() => _sinUbicacion = true);
      return;
    }
    setState(() => _sinUbicacion = false);
    mostrarNotificacion(context, 'Te mostramos dónde estás.');
    if (moves == _moves) _flyTo(point, 15);
  }

  /// Vuela la cámara; con movimiento reducido salta sin animar.
  void _flyTo(LatLng to, double zoom) {
    if (!_ready) return;
    final from = _map.camera.center;
    final fromZoom = _map.camera.zoom;
    if (MediaQuery.disableAnimationsOf(context)) {
      _map.move(to, zoom);
      _scheduleReload();
      return;
    }
    final distanceKm = const Distance().as(LengthUnit.Kilometer, from, to);
    final dip = math.min(3.0, math.log(1 + distanceKm) / 2);
    if (_flightStep != null) _flight.removeListener(_flightStep!);
    _flightStep = () {
      final t = curvaVdl.transform(_flight.value);
      final lat = from.latitude + (to.latitude - from.latitude) * t;
      final lon = from.longitude + (to.longitude - from.longitude) * t;
      final z = fromZoom + (zoom - fromZoom) * t - dip * math.sin(math.pi * t);
      _map.move(LatLng(lat, lon), z);
    };
    _flight
      ..addListener(_flightStep!)
      ..forward(from: 0).whenComplete(_scheduleReload);
  }

  /// Vuela a un sitio dejándolo en el centro de la parte del mapa que se ve.
  void _irASitio(LatLng punto, double zoom) {
    // La hoja se mide cuando ya enseña el sitio elegido.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_ready) return;
      final tapado = tamano(context) == Vdl.amplio
          ? const Offset(-_panel / 2, 0)
          : Offset(0, (_hojaKey.currentContext?.size?.height ?? MediaQuery.sizeOf(context).height * 0.3) / 2);
      final centro = _map.camera.projectAtZoom(punto, zoom);
      _flyTo(_map.camera.unprojectAtZoom(centro + tapado, zoom), zoom);
    });
  }

  void _elegirLugar(Lugar lugar) {
    _moves++;
    setState(() {
      _lugarId = lugar.id;
      _guardado = lugar;
      _punto = lugar.punto;
      _porCentrar = null;
      _grupo = null;
      _pin = null;
      _lista = false;
    });
    _irASitio(lugar.punto, math.max(_map.camera.zoom, _aproximado(lugar) ? 13.0 : 15.0));
  }

  void _tocarGrupo(Grupo grupo) {
    _moves++;
    const crs = Epsg3857();
    final puntos = [for (final l in grupo.lugares) l.punto];
    final pixeles = [for (final p in puntos) crs.latLngToOffset(p, _zoomMaximo)];
    final separable = pixeles.any((a) => pixeles.any((b) => (a - b).distance > 46));
    setState(() {
      _lugarId = null;
      _pin = null;
      _lista = !separable;
      _grupo = separable ? null : {for (final l in grupo.lugares) l.id};
    });
    if (!separable) return;
    final ventana = MediaQuery.sizeOf(context);
    final encaje = CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(puntos),
      padding: tamano(context) == Vdl.amplio
          ? EdgeInsets.fromLTRB(_panel + 80, ventana.height * 0.15, 100, ventana.height * 0.15)
          : EdgeInsets.symmetric(horizontal: ventana.width * 0.15, vertical: ventana.height * 0.25),
      maxZoom: _zoomMaximo,
    ).fit(_map.camera);
    _flyTo(encaje.center, math.max(encaje.zoom, _map.camera.zoom));
  }

  void _filtrar(String categoria) => setState(() {
    _categoria = _categoria == categoria ? null : categoria;
    _lugarId = null;
    if (_grupo != null) _lista = false;
    _grupo = null;
  });

  Future<void> _elegirEpoca() async {
    final c = VdlColors.of(context);
    final deTipo = _stories.where(_delTipo);
    final cuantas = {for (final e in _Epoca.values) e: deTipo.where((s) => _Epoca.de(s.decade) == e).length};
    final respuesta = await showModalBottomSheet<({_Epoca? epoca})>(
      context: context,
      barrierColor: c.scrim,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null,
      builder: (context) => _HojaEpoca(elegida: _epoca, cuantas: cuantas, total: deTipo.length),
    );
    if (!mounted || respuesta == null || respuesta.epoca == _epoca) return;
    setState(() {
      _epoca = respuesta.epoca;
      _lugarId = null;
      if (_grupo != null) _lista = false;
      _grupo = null;
    });
  }

  void _abrirLista() => setState(() {
    _lista = true;
    _grupo = null;
  });

  void _cerrarLista() => setState(() {
    _lista = false;
    _grupo = null;
  });

  final _hojaAbierta = ValueNotifier(false);

  /// Si hay algo abierto sobre el mapa que el botón de atrás deba cerrar antes.
  ValueListenable<bool> get hojaAbierta => _hojaAbierta;

  void cerrarHoja() => setState(() {
    _lugarId = null;
    _grupo = null;
    _pin = null;
    _lista = false;
  });

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    // Avisar mientras se compone haría reconstruir al armazón a destiempo.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _avisarHoja());
    } else {
      _avisarHoja();
    }
  }

  void _avisarHoja() {
    if (!mounted) return;
    _hojaAbierta.value = _lugarId != null || _grupo != null || _pin != null || _lista;
  }

  void _tocarMapa(LatLng point) {
    _moves++;
    if (_lugarId != null || _lista) {
      setState(() {
        _lugarId = null;
        _grupo = null;
        _lista = false;
      });
      return;
    }
    setState(() => _pin = point);
  }

  void _zoom(double delta) {
    _moves++;
    final camera = _map.camera;
    _flyTo(camera.center, (camera.zoom + delta).clamp(3.0, _zoomMaximo));
  }

  void _contarCentro() {
    final camara = _ready ? _map.camera : null;
    // De lejos, el centro no señala ningún sitio.
    widget.onLeaveStory(camara != null && camara.zoom >= 15 ? camara.center : null);
  }

  void _contarAqui() {
    final pin = _pin;
    if (pin == null) return;
    widget.onLeaveStory(pin);
  }

  void _cancelarPin() => setState(() => _pin = null);

  void _alMover(double zoom) {
    final paso = _paso(zoom);
    if (paso == _zoomPaso) return;
    // El mapa también avisa mientras se compone la pantalla.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _zoomPaso = paso);
      });
    } else {
      setState(() => _zoomPaso = paso);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inicio == null) return const Center(child: Cargando(texto: 'Cargando el mapa…', bloques: 0));
    final amplio = tamano(context) == Vdl.amplio;
    return Stack(
      children: [
        // El mapa va siempre primero para que no se rehaga al cambiar de ancho.
        Positioned.fill(child: _lienzo()),
        if (amplio) ..._amplio(context) else ..._compacto(context),
      ],
    );
  }

  // ---- Móvil y tableta: mapa a pantalla completa, buscador arriba y hoja ----

  List<Widget> _compacto(BuildContext context) {
    final botones = !_lista && _lugar == null && _pin == null;
    return [
      if (!_teclado)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_lista && MediaQuery.accessibleNavigationOf(context))
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 14, bottom: 10),
                    child: _Zoom(onZoom: _zoom),
                  ),
                ),
              if (botones)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(alignment: Alignment.centerLeft, child: _contar()),
                      ),
                      const SizedBox(width: 12),
                      _irADondeEstoy(),
                    ],
                  ),
                ),
              const Align(alignment: Alignment.centerRight, child: AtribucionMapa()),
              _hoja(context),
            ],
          ),
        ),
      // Encima de la hoja, para que los lugares encontrados no queden tapados.
      // Con clave: al irse la hoja no puede rehacerse, o se cierra el teclado.
      Positioned(
        key: const ValueKey('buscador'),
        left: 0,
        right: 0,
        top: 0,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buscador(),
                if (!_teclado) ...[const SizedBox(height: 10), _filtros(context, enFila: true), ..._avisos(context)],
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _hoja(BuildContext context) {
    final c = VdlColors.of(context);
    final alto = MediaQuery.sizeOf(context).height;
    final lugar = _lugar;
    final Widget contenido;
    var maximo = 0.6;
    var conDesplazamiento = false;
    if (lugar != null) {
      contenido = _sitio(context, lugar, amplio: false);
      maximo = 0.85;
    } else if (_lista) {
      contenido = _listado(context);
      maximo = 0.7;
    } else if (_pin != null) {
      contenido = _SitioNuevo(onContar: _contarAqui, onCancelar: _cancelarPin);
      conDesplazamiento = true;
    } else {
      conDesplazamiento = true;
      contenido = PlacaPulsable(
        onPressed: _abrirLista,
        hunde: false,
        minimo: const Size(48, 56),
        alineacion: Alignment.centerLeft,
        child: Row(
          children: [
            Expanded(child: Text(_titular(), style: Theme.of(context).textTheme.titleMedium)),
            const SizedBox(width: 8),
            Icon(LucideIcons.chevronUp, size: 22, color: c.acento),
          ],
        ),
      );
    }
    return GestureDetector(
      // Arrastrar la hoja hacia arriba abre la lista y hacia abajo la cierra;
      // lo mismo se puede hacer con sus botones.
      onVerticalDragEnd: (detalles) {
        final v = detalles.primaryVelocity ?? 0;
        if (v < -200 && !_lista && lugar == null && _pin == null) _abrirLista();
        if (v > 200) {
          setState(() {
            if (_lista) {
              _lista = false;
              _grupo = null;
            } else {
              _lugarId = null;
              _pin = null;
            }
          });
        }
      },
      child: Container(
        constraints: BoxConstraints(maxHeight: alto * maximo),
        decoration: BoxDecoration(
          color: c.superficie,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          boxShadow: [sombraPlaca(c, 3)],
        ),
        child: SafeArea(
          top: false,
          child: AnimatedSize(
            duration: duracion(context, const Duration(milliseconds: 200)),
            curve: curvaVdl,
            alignment: Alignment.bottomCenter,
            child: Column(
              key: _hojaKey,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(color: c.filete, borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: conDesplazamiento ? SingleChildScrollView(child: contenido) : contenido,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Escritorio: panel flotante a la izquierda ----

  List<Widget> _amplio(BuildContext context) {
    final c = VdlColors.of(context);
    final lugar = _lugar;
    final enLista = lugar == null && _pin == null;
    final historias = enLista ? _enLaLista : const <StoryPin>[];
    return [
      Positioned(
        right: 16,
        top: 16,
        child: SafeArea(child: _Zoom(onZoom: _zoom)),
      ),
      Positioned(
        right: 16,
        bottom: 0,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [_irADondeEstoy(), const SizedBox(height: 12), const AtribucionMapa()],
          ),
        ),
      ),
      Positioned(
        left: 16,
        top: 16,
        bottom: 16,
        width: _panel - 16,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [sombraPlaca(c, 3)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          SliverList.list(
                            children: [
                              _buscador(),
                              const SizedBox(height: 12),
                              _filtros(context, enFila: false),
                              ..._avisos(context),
                              const SizedBox(height: 16),
                              if (lugar != null)
                                _sitio(context, lugar, amplio: true)
                              else if (_pin != null)
                                _SitioNuevo(onContar: _contarAqui, onCancelar: _cancelarPin)
                              else
                                _cabeceraLista(context, amplio: true),
                            ],
                          ),
                          if (enLista)
                            SliverList.builder(
                              itemCount: historias.length,
                              itemBuilder: (_, i) => _fila(historias[i], conSitio: true),
                            ),
                          if (enLista && historias.isEmpty && !_cargando)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'Toca el mapa en el sitio donde pasó algo para contarlo.',
                                  style: Theme.of(context).textTheme.bodyMedium!
                                      .copyWith(fontSize: 17, color: c.piedra),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (enLista) Padding(padding: const EdgeInsets.all(16), child: _contar(expandir: true)),
            ],
          ),
        ),
      ),
    ];
  }

  // ---- Piezas comunes ----

  String _titular() {
    if (_cargando && _stories.isEmpty) return 'Cargando el mapa…';
    final lugares = _lugares;
    final grupo = _grupo;
    if (grupo != null) {
      final n = lugares.where((l) => grupo.contains(l.id)).fold(0, (suma, l) => suma + l.historias.length);
      return '${recuentoHistorias(n)} en este punto';
    }
    final n = _filtradas.length;
    if (n > 0 && _stories.length >= _limite) {
      final todas = _categoria == null && _epoca == null;
      return 'Más de ${todas ? '$_limite historias' : recuentoHistorias(n)} en esta zona';
    }
    if (n > 0) return '${recuentoHistorias(n)} en esta zona';
    if (_epoca != null) return 'Aquí no hay ninguna con esos filtros';
    return _categoria == null ? 'Aquí todavía no hay historias' : 'Aquí no hay ninguna de ese tipo';
  }

  Widget _fila(StoryPin h, {bool conSitio = false}) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: FichaHistoria.de(h, compacta: true, conSitio: conSitio, onTap: () => openStory(context, h)),
  );

  /// Lo que enseña la lista: lo de la zona o, si se tocó un grupo que no se
  /// puede separar, solo lo suyo.
  List<StoryPin> get _enLaLista {
    final grupo = _grupo;
    if (grupo == null) return _filtradas;
    return [
      for (final l in _lugares)
        if (grupo.contains(l.id)) ...l.historias,
    ];
  }

  Widget _cabeceraLista(BuildContext context, {required bool amplio}) => Row(
    children: [
      Expanded(
        child: Semantics(header: true, child: Text(_titular(), style: Theme.of(context).textTheme.titleMedium)),
      ),
      if (!amplio || _grupo != null) ...[
        const SizedBox(width: 8),
        _Redondo(etiqueta: 'Cerrar la lista', icono: LucideIcons.chevronDown, onPressed: _cerrarLista),
      ],
    ],
  );

  Widget _listado(BuildContext context) {
    final historias = _enLaLista;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _cabeceraLista(context, amplio: false),
        const SizedBox(height: 4),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8, top: 4),
            itemCount: historias.length,
            itemBuilder: (_, i) => _fila(historias[i], conSitio: true),
          ),
        ),
      ],
    );
  }

  Widget _sitio(BuildContext context, Lugar lugar, {required bool amplio}) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final fichas = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [for (final h in lugar.historias) _fila(h)],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(header: true, child: Text(lugar.nombre, style: letra.titleLarge)),
                  Text(recuentoHistorias(lugar.historias.length), style: registro.copyWith(color: c.piedra)),
                  if (_aproximado(lugar)) Text('Zona aproximada', style: registro.copyWith(color: c.piedra)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _Redondo(etiqueta: 'Cerrar', icono: LucideIcons.x, onPressed: () => setState(() => _lugarId = null)),
          ],
        ),
        const SizedBox(height: 4),
        if (amplio)
          fichas
        else
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
              child: SingleChildScrollView(child: fichas),
            ),
          ),
        const SizedBox(height: 12),
        BotonPlaca(
          etiqueta: 'Contar otra de este sitio',
          icono: LucideIcons.plus,
          expandir: true,
          onPressed: () => widget.onLeaveStory(lugar.punto, lugar.nombre, _aproximado(lugar)),
        ),
      ],
    );
  }

  Widget _contar({bool expandir = false}) => BotonPlaca(
    etiqueta: 'Contar algo de aquí',
    icono: LucideIcons.plus,
    expandir: expandir,
    onPressed: _contarCentro,
  );

  Widget _irADondeEstoy() => _Redondo(
    etiqueta: 'Ir a donde estoy',
    icono: _localizando ? LucideIcons.hourglass : LucideIcons.locateFixed,
    lado: 54,
    onPressed: _aqui,
  );

  Widget _filtros(BuildContext context, {required bool enFila}) {
    final c = VdlColors.of(context);
    final brillo = Theme.of(context).brightness;
    final letra = Theme.of(context).textTheme.labelLarge!;
    Widget pildora(String categoria) {
      final tipo = TipoVisual.de(categoria);
      final elegida = _categoria == categoria;
      return PlacaPulsable(
        onPressed: () => _filtrar(categoria),
        seleccionado: elegida,
        color: elegida ? c.tinta : c.superficie,
        sombra: sombraPlaca(c),
        radio: 23,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tipo.icono, size: 18, color: elegida ? c.superficie : tipo.texto(brillo)),
            const SizedBox(width: 8),
            Text(
              categoryLabel(categoria),
              style: letra.copyWith(fontSize: 16, height: 1.2, color: elegida ? c.superficie : c.tinta),
            ),
          ],
        ),
      );
    }

    final conEpoca = _epoca != null;
    final pildoraEpoca = PlacaPulsable(
      onPressed: _elegirEpoca,
      seleccionado: conEpoca,
      color: conEpoca ? c.tinta : c.superficie,
      sombra: sombraPlaca(c),
      radio: 23,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.calendar, size: 18, color: conEpoca ? c.superficie : c.tinta),
          const SizedBox(width: 8),
          Text(
            _epoca?.nombre ?? 'Época',
            style: letra.copyWith(fontSize: 16, height: 1.2, color: conEpoca ? c.superficie : c.tinta),
          ),
        ],
      ),
    );

    final pildoras = [for (final categoria in storyCategories) pildora(categoria), pildoraEpoca];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Filtrar por tipo y época',
      child: enFila
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [for (final p in pildoras) Padding(padding: const EdgeInsets.only(right: 8), child: p)],
              ),
            )
          : Wrap(spacing: 8, runSpacing: 8, children: pildoras),
    );
  }

  List<Widget> _avisos(BuildContext context) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final ruta = ios
        ? 'Ajustes › Voces del Lugar › Ubicación'
        : 'Ajustes › Aplicaciones › Voces del Lugar › Permisos › Ubicación';
    return [
      if (_sinUbicacion) ...[
        const SizedBox(height: 10),
        if (kIsWeb)
          const Aviso(
            tono: TonoAviso.aviso,
            titulo: 'No sabemos dónde estás',
            texto: 'Tu navegador no ha dado permiso de ubicación. Busca el pueblo o barrio arriba.',
          )
        else
          Aviso(
            tono: TonoAviso.aviso,
            titulo: 'No sabemos dónde estás',
            texto: 'Busca el pueblo o barrio arriba, o da permiso en $ruta.',
            accion: BotonPlaca(
              etiqueta: 'Abrir Ajustes',
              icono: LucideIcons.settings,
              variante: VarianteBoton.secundario,
              tamano: TamanoBoton.medio,
              onPressed: widget.abrirAjustes,
            ),
          ),
      ],
      if (_sinConexion) ...[const SizedBox(height: 10), AvisoSinConexion(onRetry: reload)],
    ];
  }

  Widget _buscador() => BuscadorLugares(
    api: widget.api,
    onLugar: _goToPlace,
    onHistoria: (h) => openStory(context, h),
    alFinal: _botonCuenta(),
  );

  Widget _botonCuenta() {
    final c = VdlColors.of(context);
    final nombre = widget.api.account?.displayName.trim() ?? '';
    return _Redondo(
      etiqueta: 'Tu cuenta',
      color: nombre.isEmpty ? c.filete : c.acento,
      sombra: false,
      onPressed: widget.onCuenta,
      child: nombre.isEmpty
          ? Icon(LucideIcons.user, size: 22, color: c.tinta)
          : ExcludeSemantics(
              child: Text(
                nombre.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: Theme.of(context).textTheme.labelLarge!.copyWith(fontSize: 20, color: c.sobreAcento),
              ),
            ),
    );
  }

  List<Marker> _marcadores(TextScaler escala) {
    final lugares = _lugares;
    final zoom = _zoomPaso ?? _paso(_inicio!.zoom);
    final clave = (_stories, _categoria, _epoca, _lugarId, escala, zoom);
    if (clave == _claveMarcas) return _marcas;
    _claveMarcas = clave;
    final grupos = agrupar(lugares, zoom, aparte: _lugarId);
    final textos = rotulos(grupos, zoom, escala);
    Marker marca(Grupo g) {
      if (!g.solo) {
        final lado = CirculoGrupo.lado(g.historias);
        return Marker(
          point: g.punto,
          width: lado,
          height: lado,
          child: CirculoGrupo(grupo: g, onTap: () => _tocarGrupo(g)),
        );
      }
      final l = g.lugares.first;
      final elegida = l.id == _lugarId;
      final medida = Chincheta.medida(elegida: elegida);
      return Marker(
        point: l.punto,
        width: medida.width,
        height: medida.height,
        alignment: Alignment.topCenter,
        child: Chincheta(
          lugar: l,
          elegida: elegida,
          rotulo: elegida ? null : textos[l.id],
          onTap: () => _elegirLugar(l),
        ),
      );
    }

    bool elegido(Grupo g) => g.solo && g.lugares.first.id == _lugarId;
    return _marcas = [
      for (final g in grupos)
        if (!elegido(g)) marca(g),
      for (final g in grupos)
        if (elegido(g)) marca(g),
    ];
  }

  Widget _lienzo() {
    final inicio = _inicio!;
    final marcas = _marcadores(MediaQuery.textScalerOf(context));
    return Semantics(
      label: 'Mapa',
      child: FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: inicio.centro,
          initialZoom: inicio.zoom,
          minZoom: 3,
          maxZoom: _zoomMaximo,
          cameraConstraint: limiteMundo,
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          backgroundColor: VdlColors.of(context).fondo,
          onMapReady: () {
            _ready = true;
            reload();
            if (_lugarId != null) _irASitio(inicio.centro, inicio.zoom);
            _startNearUser();
          },
          onTap: (_, point) => _tocarMapa(point),
          onLongPress: (_, point) => setState(() {
            _pin = point;
            _lugarId = null;
            _grupo = null;
            _lista = false;
          }),
          onPositionChanged: (camara, _) => _alMover(camara.zoom),
          onMapEvent: (event) {
            if (event.source == MapEventSource.nonRotatedSizeChange) {
              if (_sinMedida) reload();
            } else if (event.source != MapEventSource.mapController) {
              // Un gesto manda sobre el vuelo; sin cancelar, para que aún recargue.
              if (_flight.isAnimating) _flight.stop(canceled: false);
              _moves++;
              _scheduleReload();
            }
          },
        ),
        children: [
          if (widget.conTeselas) const FondoMapa(),
          if (_aproximado(_lugar))
            Builder(
              builder: (context) =>
                  MapCamera.of(context).zoom >= 12 ? capaZonas(context, [_lugar!.punto]) : const SizedBox.shrink(),
            ),
          MarkerLayer(
            markers: [
              ...marcas,
              if (_pin != null)
                Marker(
                  point: _pin!,
                  width: PinNuevo.medida.width,
                  height: PinNuevo.medida.height,
                  alignment: Alignment.topCenter,
                  child: const PinNuevo(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HojaEpoca extends StatelessWidget {
  const _HojaEpoca({required this.elegida, required this.cuantas, required this.total});

  final _Epoca? elegida;
  final Map<_Epoca, int> cuantas;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    Widget opcion(_Epoca? epoca) {
      final marcada = epoca == elegida;
      final n = epoca == null ? total : cuantas[epoca]!;
      return PlacaPulsable(
        onPressed: () => Navigator.pop(context, (epoca: epoca)),
        seleccionado: marcada,
        color: marcada ? c.acentoVelo : null,
        hunde: false,
        alineacion: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Icon(marcada ? LucideIcons.circleDot : LucideIcons.circle, size: 22, color: c.acento),
            const SizedBox(width: 12),
            Expanded(child: Text(epoca?.nombre ?? 'Cualquiera', style: letra.bodyMedium!.copyWith(fontSize: 17))),
            const SizedBox(width: 8),
            Text(
              '$n',
              semanticsLabel: recuentoHistorias(n),
              style: registro.copyWith(color: c.piedra),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: c.superficie,
        border: Border(top: BorderSide(color: c.filete)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text('Época', style: letra.titleLarge)),
              const SizedBox(height: 8),
              opcion(null),
              for (final e in _Epoca.values) opcion(e),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lo que se ofrece al tocar un punto del mapa donde no hay nada.
class _SitioNuevo extends StatelessWidget {
  const _SitioNuevo({required this.onContar, required this.onCancelar});

  final VoidCallback onContar;
  final VoidCallback onCancelar;

  @override
  Widget build(BuildContext context) {
    final letra = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(header: true, child: Text('¿Pasó algo aquí?', style: letra.titleLarge!.copyWith(fontSize: 22))),
        const SizedBox(height: 4),
        Text(
          'Cuéntalo y quedará marcado en el mapa.',
          style: letra.bodyMedium!.copyWith(fontSize: 17, color: VdlColors.of(context).piedra),
        ),
        const SizedBox(height: 12),
        BotonPlaca(etiqueta: 'Contarlo aquí', icono: LucideIcons.mic, expandir: true, onPressed: onContar),
        const SizedBox(height: 4),
        Center(
          child: EnlaceDiscreto(etiqueta: 'Cancelar', onPressed: onCancelar),
        ),
      ],
    );
  }
}

/// Botón redondo con icono, el que flota sobre el mapa o cierra la hoja.
class _Redondo extends StatelessWidget {
  const _Redondo({
    required this.etiqueta,
    required this.onPressed,
    this.icono,
    this.child,
    this.color,
    this.lado = 48,
    this.sombra = true,
  });

  final String etiqueta;
  final VoidCallback onPressed;
  final IconData? icono;
  final Widget? child;
  final Color? color;
  final double lado;
  final bool sombra;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    return Tooltip(
      message: etiqueta,
      excludeFromSemantics: true,
      child: PlacaPulsable(
        onPressed: onPressed,
        etiqueta: etiqueta,
        color: color ?? c.superficie,
        sombra: sombra ? sombraPlaca(c) : null,
        radio: lado / 2,
        minimo: Size(lado, lado),
        child: child ?? Icon(icono, size: 24, color: c.tinta),
      ),
    );
  }
}

/// Acercar y alejar con botones: el mapa no depende solo del gesto.
class _Zoom extends StatelessWidget {
  const _Zoom({required this.onZoom});

  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    Widget boton(String etiqueta, IconData icono, double delta) => Tooltip(
      message: etiqueta,
      excludeFromSemantics: true,
      child: PlacaPulsable(
        onPressed: () => onZoom(delta),
        etiqueta: etiqueta,
        radio: 26,
        minimo: const Size(52, 52),
        child: Icon(icono, size: 26, color: c.tinta),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [sombraPlaca(c)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          boton('Acercar', LucideIcons.plus, 1),
          Container(width: 52, height: 1.5, color: c.filete),
          boton('Alejar', LucideIcons.minus, -1),
        ],
      ),
    );
  }
}
