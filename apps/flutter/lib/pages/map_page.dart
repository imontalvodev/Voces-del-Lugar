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
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/barra_anos.dart';
import 'package:voces/ui/buscador.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/cosas.dart';
import 'package:voces/ui/estados.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/fondo_mapa.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/permiso.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/zona.dart';

/// Sin centro guardado ni ubicación, el mapa enseña España entera.
const _inicioPorDefecto = (centro: LatLng(40.2, -3.7), zoom: 6.0);

/// En el móvil la hoja tapa media pantalla: más al sur, España queda encima.
const _inicioEnMovil = (centro: LatLng(37.4, -3.7), zoom: 5.4);

const _zoomMaximo = 18.5;

/// Ancho del panel de escritorio más su margen.
const _panel = 416.0;

/// El zoom a cuartos: las chinchetas solo se recalculan al cambiar de paso.
double _paso(double zoom) => (zoom * 4).round() / 4;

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

  /// Una de [epocas] o [sinFecha]; sin época se ven todas.
  int? _epoca;
  Timer? _porEncuadrar;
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

  LatLng? _centro;
  (List<StoryPin>, int?)? _claveLugares;
  List<StoryPin> _filtradas = [];
  List<Lugar> _lugaresFiltrados = [];
  (List<StoryPin>, int?, String?, TextScaler, double)? _claveMarcas;
  List<Marker> _marcas = [];

  /// Las de otras épocas: se ven en gris, para que el mapa no se vacíe.
  List<Marker> _apagadas = [];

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
    _porEncuadrar?.cancel();
    _flight.dispose();
    _hojaAbierta.dispose();
    super.dispose();
  }

  Future<void> _cargarInicio() async {
    ({LatLng centro, double zoom})? guardada;
    try {
      final prefs = await SharedPreferences.getInstance();
      final guardado = prefs.getStringList('mapa_centro');
      if (guardado != null && guardado.length == 3) {
        guardada = (
          centro: LatLng(double.parse(guardado[0]), double.parse(guardado[1])),
          zoom: double.parse(guardado[2]),
        );
      }
    } catch (_) {}
    // «Ver en el mapa» puede haber fijado ya dónde empezar.
    if (!mounted) return;
    final inicio = guardada ?? (tamano(context) == Vdl.amplio ? _inicioPorDefecto : _inicioEnMovil);
    setState(() => _inicio ??= inicio);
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
      // La época elegida podría esconder justo el sitio que se pide.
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

  bool _pasa(StoryPin s) => _epoca == null || epocaDe(s.decade) == _epoca;

  List<Lugar> get _lugares {
    final clave = (_stories, _epoca);
    if (clave != _claveLugares) {
      _claveLugares = clave;
      _filtradas = _epoca == null ? _stories : _stories.where(_pasa).toList();
      _lugaresFiltrados = lugaresDe(_filtradas);
    }
    return _lugaresFiltrados;
  }

  /// La historia que se destaca bajo la barra: la más cercana al centro de lo
  /// que se ve al llegar las historias, no al mover el mapa.
  StoryPin? get _masCercana {
    final centro = _centro;
    if (centro == null) return _filtradas.firstOrNull;
    double lejos(StoryPin s) =>
        math.pow(s.point.latitude - centro.latitude, 2) +
        math.pow((s.point.longitude - centro.longitude) * math.cos(centro.latitudeInRad), 2).toDouble();
    return _filtradas.isEmpty ? null : _filtradas.reduce((a, b) => lejos(b) < lejos(a) ? b : a);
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
        _centro = _centroVisible(camara);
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

  /// El centro de la parte del mapa que no tapa la hoja ni el panel.
  LatLng _centroVisible(MapCamera camara) {
    final tapado = tamano(context) == Vdl.amplio
        ? const Offset(_panel / 2, 0)
        : Offset(0, -(_hojaKey.currentContext?.size?.height ?? 0) / 2);
    return camara.screenOffsetToLatLng(camara.nonRotatedSize.center(tapado));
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
    final separable = pixeles.any((a) => pixeles.any((b) => (a - b).distance > cercania));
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

  void _elegirEpoca(int? epoca) {
    if (epoca == _epoca) return;
    _moves++;
    setState(() {
      _epoca = epoca;
      _lugarId = null;
      _pin = null;
      if (_grupo != null) _lista = false;
      _grupo = null;
    });
    // Al arrastrar se pasa por varias: el mapa se mueve al parar.
    _porEncuadrar?.cancel();
    final moves = _moves;
    _porEncuadrar = Timer(const Duration(milliseconds: 350), () => _encuadrar(moves));
  }

  /// Si alguna de la época elegida queda tapada, aleja el mapa hasta verlas
  /// todas. Nunca lo acerca: dejaría fuera las de otras épocas.
  void _encuadrar(int moves) {
    // Quien mira ha movido el mapa mientras tanto: manda su dedo.
    if (!mounted || moves != _moves) return;
    // A mitad de vuelo la cámara no dice dónde va a quedar.
    if (_flight.isAnimating) {
      _porEncuadrar = Timer(const Duration(milliseconds: 100), () => _encuadrar(moves));
      return;
    }
    final puntos = [for (final l in _lugares) l.punto];
    if (!_ready || _epoca == null || _lugarId != null || puntos.isEmpty) return;
    final ventana = MediaQuery.sizeOf(context);
    final hoja = _hojaKey.currentContext?.size?.height ?? 0;
    final margen = tamano(context) == Vdl.amplio
        ? const EdgeInsets.fromLTRB(_panel + 60, 90, 90, 60)
        : EdgeInsets.fromLTRB(60, MediaQuery.paddingOf(context).top + 150, 60, hoja + 110);
    final libre = margen.deflateRect(Offset.zero & ventana);
    if (libre.width < 60 || libre.height < 60) return;
    if (puntos.every((p) => libre.contains(_map.camera.latLngToScreenOffset(p)))) return;
    final encaje = CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(puntos),
      padding: margen,
      maxZoom: _map.camera.zoom,
    ).fit(_map.camera);
    _flyTo(encaje.center, encaje.zoom);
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
                if (!_teclado) ...[..._avisos(context)],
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
      final primera = _masCercana;
      contenido = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [_anos(context, conLista: true), if (primera != null) _fila(primera, conSitio: true)],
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
          boxShadow: [sombraPlaca(c)],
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
            boxShadow: [sombraPlaca(c)],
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
                              ..._avisos(context),
                              const SizedBox(height: 4),
                              if (lugar != null)
                                _sitio(context, lugar, amplio: true)
                              else if (_pin != null)
                                _SitioNuevo(onContar: _contarAqui, onCancelar: _cancelarPin)
                              else if (_grupo != null)
                                _cabeceraLista(context)
                              else
                                _anos(context, conLista: false),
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
      return 'Más de ${_epoca == null ? '$_limite historias' : recuentoHistorias(n)} en esta zona';
    }
    if (n > 0) return '${recuentoHistorias(n)} en esta zona';
    return _epoca == null ? 'Aquí todavía no hay historias' : 'Aquí nadie ha contado nada de entonces';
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

  /// La barra de años con lo que se está viendo.
  Widget _anos(BuildContext context, {required bool conLista}) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final cuantas = <int, int>{};
    for (final h in _stories) {
      cuantas.update(epocaDe(h.decade), (n) => n + 1, ifAbsent: () => 1);
    }
    final epoca = _epoca;
    if (_stories.isEmpty && epoca == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(header: true, child: Text(_titular(), style: letra.titleMedium)),
      );
    }
    Widget boton(String etiqueta, int? valor) => PlacaPulsable(
      onPressed: () => _elegirEpoca(valor),
      seleccionado: epoca == valor,
      color: epoca == valor ? c.tinta : c.ficha,
      radio: 16,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        etiqueta,
        style: letra.labelLarge!.copyWith(fontSize: 17, height: 1.2, color: epoca == valor ? c.superficie : c.tinta),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            epoca == null ? 'Todos los años' : nombreEpoca(epoca),
            style: letra.titleLarge!.copyWith(fontSize: 28, height: 1.1),
          ),
        ),
        Semantics(
          liveRegion: true,
          child: Text(_titular(), style: registro.copyWith(color: c.piedra)),
        ),
        const SizedBox(height: 8),
        BarraAnos(cuantas: cuantas, elegida: epoca, onElegir: _elegirEpoca),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            boton('Todos', null),
            if (cuantas.containsKey(sinFecha) || epoca == sinFecha) boton('Sin fecha', sinFecha),
            if (conLista && _lista)
              EnlaceDiscreto(etiqueta: 'Cerrar la lista', onPressed: _cerrarLista)
            else if (conLista && _filtradas.length > 1)
              EnlaceDiscreto(etiqueta: 'Ver la lista', onPressed: _abrirLista),
          ],
        ),
      ],
    );
  }

  Widget _cabeceraLista(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(header: true, child: Text(_titular(), style: Theme.of(context).textTheme.titleMedium)),
      ),
      const SizedBox(width: 8),
      _Redondo(etiqueta: 'Cerrar la lista', icono: LucideIcons.chevronDown, onPressed: _cerrarLista),
    ],
  );

  Widget _listado(BuildContext context) {
    final historias = _enLaLista;
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: historias.length + 1,
      itemBuilder: (_, i) => i == 0
          ? (_grupo == null ? _anos(context, conLista: true) : _cabeceraLista(context))
          : _fila(historias[i - 1], conSitio: true),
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

  Widget _contar({bool expandir = false}) =>
      BotonPlaca(etiqueta: 'Contar una', icono: LucideIcons.mic, expandir: expandir, onPressed: _contarCentro);

  Widget _irADondeEstoy() => _Redondo(
    etiqueta: 'Ir a donde estoy',
    icono: _localizando ? LucideIcons.hourglass : LucideIcons.locateFixed,
    lado: 54,
    onPressed: _aqui,
  );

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
    final clave = (_stories, _epoca, _lugarId, escala, zoom);
    if (clave == _claveMarcas) return _marcas;
    _claveMarcas = clave;
    final grupos = agrupar(lugares, zoom, aparte: _lugarId);
    final textos = rotulos(grupos, zoom, escala);
    Marker marca(Grupo g) {
      if (!g.solo) {
        return Marker(
          point: g.punto,
          width: Monton.lado,
          height: Monton.lado,
          child: Monton(grupo: g, onTap: () => _tocarGrupo(g)),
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
    final otras = _epoca == null ? const <StoryPin>[] : _stories.where((s) => !_pasa(s)).toList();
    _apagadas = [
      for (final g in agrupar(lugaresDe(otras), zoom))
        Marker(
          point: g.lugares.first.punto,
          width: 30,
          height: 30,
          child: Opacity(
            opacity: 0.6,
            child: DibujoCosa(g.lugares.first.historias.first.symbol, lado: 30, borde: false, apagada: true),
          ),
        ),
    ];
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
          if (_apagadas.isNotEmpty)
            IgnorePointer(
              child: ExcludeSemantics(child: MarkerLayer(markers: _apagadas)),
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

/// Botón con icono, el que flota sobre el mapa o cierra la hoja.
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
        radio: 16,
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
        radio: 16,
        minimo: const Size(52, 52),
        child: Icon(icono, size: 26, color: c.tinta),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(16),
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
