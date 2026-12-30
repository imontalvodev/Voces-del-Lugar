import 'dart:async';
import 'dart:math' as math;

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/avisos_push.dart';
import 'package:voces/borrador.dart';
import 'package:voces/duraciones.dart';
import 'package:voces/links.dart';
import 'package:voces/pages/entrar_page.dart';
import 'package:voces/permisos.dart';
import 'package:voces/permisos.dart' as permisos show permisoMicro, pedirMicro;
import 'package:voces/story_format.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/buscador.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/ui/ficha.dart';
import 'package:voces/ui/fotos.dart';
import 'package:voces/ui/fondo_mapa.dart';
import 'package:voces/ui/grabador.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/permiso.dart';
import 'package:voces/ui/pedir_avisos.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/cosas.dart';
import 'package:voces/ui/sello.dart';
import 'package:voces/ui/zona.dart';

const _nombresPaso = ['Sitio', 'Cosa', 'Cuándo', 'Historia', 'Quién', 'Permiso'];

const _pasoDeSitio = 1;
const _pasoDeCosa = 2;
const _pasoDeCuando = 3;
const _pasoDeHistoria = 4;
const _pasoDeQuien = 5;
const _pasoDePermiso = 6;
const _pasoHecho = 7;

/// Asistente «Contar» en seis pasos cortos y la confirmación. El borrador se guarda en el dispositivo en cada paso.
class ContarPage extends StatefulWidget {
  const ContarPage({
    super.key,
    required this.api,
    required this.onSalir,
    required this.onVerLoHecho,
    this.conTeselas = true,
    this.permisoMicro = permisos.permisoMicro,
    this.pedirMicro = permisos.pedirMicro,
  });

  final VocesApi api;
  final VoidCallback onSalir;
  final VoidCallback onVerLoHecho;
  final bool conTeselas;
  final Future<EstadoPermiso> Function() permisoMicro;
  final Future<EstadoPermiso> Function() pedirMicro;

  @override
  State<ContarPage> createState() => ContarPageState();
}

class ContarPageState extends State<ContarPage> with SingleTickerProviderStateMixin {
  Borrador _b = Borrador();
  int _paso = _pasoDeSitio;
  final _mapa = MapController();
  late final AnimationController _vuelo;
  ({LatLng desde, LatLng hasta, double zoomDesde, double zoomHasta})? _viaje;
  final _sitio = TextEditingController();
  final _titulo = TextEditingController();
  final _epoca = TextEditingController();
  final _texto = TextEditingController();
  final _narrador = TextEditingController();
  final _parentesco = TextEditingController();
  final _desplazamiento = ScrollController();
  Grabacion? _grabacion;
  final _grabador = GlobalKey<GrabadorState>();
  PlatformFile? _archivo;
  List<FotoElegida> _fotos = const [];
  int _fotosPerdidas = 0;
  List<PersonaConocida> _conocidas = const [];
  String? _conocidasDe;
  bool _intentoSitio = false;
  bool _intentoCosa = false;
  bool _intentoHistoria = false;
  bool _intentoGuardar = false;
  bool _guardando = false;
  bool _comprobando = false;
  bool _errorGuardar = false;

  /// Lo que dijo la API al no dejar guardar (el filtro), si dijo algo.
  String? _motivoError;

  /// Lo que dijo la API al pedir que se espere.
  String? _avisoServidor;
  StoryPin? _creada;
  bool _audioPerdido = false;
  bool _publicada = false;
  Timer? _guardado;
  Timer? _porFijar;

  /// La persona ha movido el mapa desde la última vez que el punto se puso solo.
  bool _movidoAMano = false;
  late final Future<void> _recuperado;

  @override
  void initState() {
    super.initState();
    _vuelo = AnimationController(vsync: this, duration: const Duration(milliseconds: 250))..addListener(_volar);
    for (final c in [_sitio, _titulo, _epoca, _texto, _narrador, _parentesco]) {
      c.addListener(_anotar);
    }
    _recuperado = _recuperar();
    unawaited(_recuperado.then((_) => _recuperarPerdidas()));
    Borrador.olvidos.addListener(_olvidar);
  }

  Future<void> _recuperarPerdidas() async {
    if (!mounted) return;
    final id = _b.id;
    final perdidas = await recuperarFotosPerdidas();
    if (perdidas.isEmpty) return;
    if (!mounted || _b.id != id) return borrarFotos(perdidas);
    final caben = maxFotos - _fotos.length;
    unawaited(borrarFotos(perdidas.skip(caben)));
    _ponerFotos([..._fotos, ...perdidas.take(caben)]);
  }

  /// Las que siguen en el dispositivo; en la web solo están en memoria.
  Future<List<FotoElegida>> _presentes(List<FotoElegida> fotos) async {
    final quedan = <FotoElegida>[];
    for (final foto in fotos) {
      if (foto.bytes == null) {
        if (kIsWeb || foto.ruta == null) continue;
        try {
          await XFile(foto.ruta!).length();
        } catch (_) {
          continue;
        }
      }
      quedan.add(foto);
    }
    return quedan;
  }

  void _ponerFotos(List<FotoElegida> fotos) => _cambiar(() {
    _fotos = fotos;
    _b.fotos = [for (final f in fotos) (id: f.id, ruta: f.ruta)];
  });

  /// Las que se quitan a mano; perder una copia no es querer borrarla.
  void _cambiarFotos(List<FotoElegida> fotos) {
    final quedan = {for (final f in fotos) f.id};
    _fotosPerdidas = 0;
    _b.fotosQuitadas = [
      ..._b.fotosQuitadas,
      if (_b.enviada)
        for (final f in _fotos)
          if (!quedan.contains(f.id)) f.id,
    ];
    _ponerFotos(fotos);
  }

  /// Distingue un audio de otro, también después de cerrar la app.
  String? get _claveAudio => switch (_b.modo) {
    'grabar' when _grabacion != null => '${_grabacion!.ruta ?? _grabacion!.duracion}-${_grabacion!.bytes.length}',
    'adjuntar' when _archivo != null => '${_archivo!.name}-${identityHashCode(_archivo)}',
    _ => null,
  };

  void _pedirConocidas() {
    final cuenta = widget.api.account?.id;
    if (cuenta == null || cuenta == _conocidasDe) return;
    _conocidasDe = cuenta;
    _conocidas = const [];
    unawaited(
      widget.api.knownPeople().then((personas) {
        if (mounted && _conocidasDe == cuenta) setState(() => _conocidas = personas);
      }, onError: (_) {}),
    );
  }

  void _marcarFallecido(bool fallecido) => _cambiar(() {
    _b.fallecido = fallecido;
    if (fallecido) {
      _darPermiso('family');
    } else if (_b.permisoDe == 'family') {
      _darPermiso(null);
    }
  });

  void _elegirPersona(PersonaConocida persona) {
    _narrador.text = persona.nombre;
    _parentesco.text = persona.parentesco ?? '';
    // El permiso lo dio otra persona, aunque se llame igual.
    _b.permiso = false;
    _marcarFallecido(persona.fallecido);
  }

  @override
  void dispose() {
    Borrador.olvidos.removeListener(_olvidar);
    _guardado?.cancel();
    _porFijar?.cancel();
    for (final c in [_sitio, _titulo, _epoca, _texto, _narrador, _parentesco]) {
      c.dispose();
    }
    _desplazamiento.dispose();
    _vuelo.dispose();
    super.dispose();
  }

  Future<void> _recuperar() async {
    final b = await Borrador.cargar();
    if (b == null || !mounted) return;
    Grabacion? grabacion;
    var perdido = false;
    final ruta = b.audioRuta;
    if (ruta != null && !kIsWeb) {
      try {
        grabacion = Grabacion(
          bytes: await XFile(ruta).readAsBytes(),
          nombre: 'grabacion.m4a',
          duracion: Duration(seconds: b.audioSegundos ?? 0),
          ruta: ruta,
        );
      } catch (_) {
        b.audioRuta = null;
      }
    }
    // En la web la grabación no queda en el borrador: solo su duración.
    if (grabacion == null && b.audioSegundos != null) {
      perdido = true;
      if (b.modo == 'grabar' && b.paso > _pasoDeHistoria) b.paso = _pasoDeHistoria;
    }
    final fotos = await _presentes([for (final f in b.fotos) FotoElegida(id: f.id, ruta: f.ruta)]);
    final perdidas = b.fotos.length - fotos.length;
    if (perdidas > 0 && b.paso > _pasoDeHistoria) b.paso = _pasoDeHistoria;
    b.fotos = [for (final f in fotos) (id: f.id, ruta: f.ruta)];
    if (!mounted) return;
    if (b.permisoDe == null) {
      b.permiso = false;
      if (b.fallecido) b.permisoDe = 'family';
    }
    // Los campos se rellenan antes de cambiar de borrador: al hacerlo, `_anotar`
    // copia todos los campos al borrador actual y pisaría lo recuperado.
    _sitio.text = b.sitio;
    _titulo.text = b.titulo;
    _epoca.text = b.epoca;
    _texto.text = b.texto;
    _narrador.text = b.narrador;
    _parentesco.text = b.parentesco;
    setState(() {
      _b = b;
      _paso = b.paso;
      _grabacion = grabacion;
      _audioPerdido = perdido;
      _fotos = fotos;
      _fotosPerdidas = perdidas;
    });
    if (_paso == _pasoDeQuien) _pedirConocidas();
    final punto = _punto;
    if (punto != null) _centrar(punto);
  }

  /// Empieza en un sitio ya elegido en el mapa («Contar la historia de este sitio»).
  Future<void> empezarEn(LatLng punto, String? nombre, {bool aproximado = false}) async {
    await _recuperado;
    await _grabador.currentState?.terminarSiGraba();
    if (!mounted || _guardando) return;
    if (_paso == _pasoHecho) {
      await _otra();
    } else if (!_b.sinContar || _grabacion != null || _archivo != null) {
      final nueva = await confirmar(
        context,
        titulo: 'Tienes una historia a medias',
        mensaje:
            'Puedes seguirla donde estaba o empezar otra en este sitio. Si empiezas otra, la anterior se borra.'
            '${_b.enviada ? _avisoEnviada : ''}',
        si: 'Empezar una nueva',
        no: 'Seguir con la que tenía',
        peligro: true,
      );
      if (!nueva || !await _borrarEnviada()) return;
      await _otra();
    } else {
      // El nombre era del sitio de antes.
      _sitio.clear();
    }
    if (!mounted) return;
    setState(() {
      _paso = _pasoDeSitio;
      _b
        ..aproximado = aproximado
        ..lat = punto.latitude
        ..lng = punto.longitude;
    });
    if (nombre != null && _sitio.text.trim().isEmpty) _sitio.text = nombre;
    _anotar();
    _centrar(punto);
  }

  /// Cada cambio se apunta en el borrador; se guarda en el dispositivo enseguida.
  void _anotar() {
    // Si ahora la cuenta otra persona, el permiso que había no era el suyo.
    if (_b.permisoDe != 'self' && _b.narrador.trim() != _narrador.text.trim()) _b.permiso = false;
    _b
      ..sitio = _sitio.text
      ..titulo = _titulo.text
      ..epoca = _epoca.text
      ..texto = _texto.text
      ..narrador = _narrador.text
      ..parentesco = _parentesco.text
      ..paso = _paso.clamp(_pasoDeSitio, _pasoDePermiso)
      ..audioRuta = _grabacion?.ruta
      ..audioSegundos = _grabacion?.duracion.inSeconds;
    _guardado?.cancel();
    _guardado = Timer(const Duration(milliseconds: 300), () => _b.guardar());
  }

  void _cambiar(VoidCallback cambio) {
    setState(cambio);
    _anotar();
  }

  LatLng? get _punto => _b.lat == null ? null : LatLng(_b.lat!, _b.lng!);

  double get _zoomMinimo => _b.aproximado ? 11 : 14;

  String get _pideAcercar =>
      _b.aproximado ? 'Acerca el mapa hasta ver el pueblo o el barrio.' : 'Acerca el mapa hasta ver la calle.';

  void _darPermiso(String? quien) {
    if (_b.permisoDe == quien) return;
    _b
      ..permisoDe = quien
      ..permiso = false;
  }

  bool get _sitioListo => _punto != null && _sitio.text.trim().isNotEmpty;

  bool get _hayHistoria => switch (_b.modo) {
    'grabar' => _grabacion != null,
    'escribir' => _texto.text.trim().isNotEmpty,
    _ => _archivo != null,
  };

  bool get _historiaLista => _hayHistoria && _titulo.text.trim().isNotEmpty;

  Future<void> _irA(int paso) async {
    // Lo que se está grabando se termina y se queda, no se pierde al salir del paso.
    await _grabador.currentState?.terminarSiGraba();
    if (!mounted) return;
    _cambiar(() => _paso = paso);
    if (paso == _pasoDeQuien) _pedirConocidas();
    if (_desplazamiento.hasClients) _desplazamiento.jumpTo(0);
  }

  Future<void> _siguiente() async {
    if (_paso == _pasoDeHistoria) await _grabador.currentState?.terminarSiGraba();
    if (!mounted) return;
    if (_paso == _pasoDeSitio && _movidoAMano) _pararYFijar();
    if (_paso == _pasoDeSitio && !_sitioListo) return setState(() => _intentoSitio = true);
    if (_paso == _pasoDeCosa && _b.cosa == null) {
      setState(() => _intentoCosa = true);
      // El aviso va arriba del todo: con la lista desplazada no se vería.
      if (_desplazamiento.hasClients) _desplazamiento.jumpTo(0);
      return;
    }
    if (_paso == _pasoDeHistoria && !_historiaLista) return setState(() => _intentoHistoria = true);
    await _irA(_paso + 1);
  }

  /// Atrás del sistema o del asistente: paso anterior; en el primero, pregunta.
  Future<void> atras() async {
    if (_guardando) return;
    if (_paso == _pasoHecho) return _otra(salir: true);
    if (_paso > 1) return _irA(_paso - 1);
    await _salir();
  }

  Future<void> _salir() async {
    if (_guardando) return;
    // `true` guarda para luego, `false` borra y cerrar de otra forma es seguir aquí.
    final guardar = await showDialog<bool>(
      context: context,
      barrierColor: VdlColors.of(context).scrim,
      animationStyle: MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null,
      builder: (context) => DialogoVdl(
        titulo: '¿Salir sin guardar?',
        acciones: [
          BotonPlaca(etiqueta: 'Guardar y seguir luego', expandir: true, onPressed: () => Navigator.pop(context, true)),
          BotonPlaca(
            etiqueta: 'Salir y borrar lo que llevo',
            expandir: true,
            variante: VarianteBoton.peligro,
            onPressed: () => Navigator.pop(context, false),
          ),
          BotonPlaca(
            etiqueta: 'Seguir contando',
            expandir: true,
            variante: VarianteBoton.secundario,
            onPressed: () => Navigator.pop(context),
          ),
        ],
        child: Text(
          '${kIsWeb && (_grabacion != null || _fotos.isNotEmpty) ? 'Puedes dejarlo para luego, pero la grabación y las fotos se pierden si cierras la página.' : 'Puedes dejarlo para luego.'}'
          ' Si lo borras, se perderá lo que has grabado o escrito.'
          '${_b.enviada ? _avisoEnviada : ''}',
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 17),
        ),
      ),
    );
    if (guardar == null || !mounted) return;
    await _grabador.currentState?.terminarSiGraba();
    if (!mounted) return;
    if (!guardar) {
      if (await _borrarEnviada()) await _otra(salir: true);
      return;
    }
    _anotar();
    _guardado?.cancel();
    await _b.guardar();
    widget.onSalir();
  }

  static const _avisoEnviada = ' Lo que ya se hubiera publicado también se quita del mapa.';

  /// Borra del servidor lo que llegara de un intento a medias.
  Future<bool> _borrarEnviada() async {
    if (!_b.enviada) return true;
    if (widget.api.account == null && !await _entrar()) return false;
    try {
      await widget.api.deleteStory(_b.id);
    } on ApiException catch (e) {
      if (e.status != 404 && e.status != 410) return _noBorrada();
    } catch (_) {
      return _noBorrada();
    }
    return mounted;
  }

  bool _noBorrada() {
    if (mounted) {
      mostrarNotificacion(context, 'No se ha podido borrar. Prueba otra vez cuando tengas conexión.');
    }
    return false;
  }

  Future<void> _otra({bool salir = false}) async {
    _guardado?.cancel();
    final ruta = _grabacion?.ruta;
    await Borrador.borrar();
    unawaited(borrarGrabacion(ruta));
    unawaited(borrarFotos(_fotos));
    if (!mounted) return;
    setState(() {
      _b = Borrador();
      _fotos = const [];
      _fotosPerdidas = 0;
      _conocidas = const [];
      _conocidasDe = null;
      _paso = _pasoDeSitio;
      _grabacion = null;
      _archivo = null;
      _intentoSitio = _intentoCosa = _intentoHistoria = _intentoGuardar = _errorGuardar = false;
      _creada = null;
      _audioPerdido = false;
      _motivoError = _avisoServidor = null;
      _publicada = false;
    });
    for (final c in [_sitio, _titulo, _epoca, _texto, _narrador, _parentesco]) {
      c.clear();
    }
    _guardado?.cancel();
    await Borrador.borrar();
    if (salir) widget.onSalir();
  }

  Future<void> _olvidar() async {
    _guardado?.cancel();
    _yaNoEsAMano();
    _vuelo.stop();
    await _recuperado;
    await _grabador.currentState?.terminarSiGraba();
    if (mounted) await _otra();
  }

  Future<bool> _entrar({bool caducada = false}) async {
    final hecho = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EntrarPage(api: widget.api, sesionCaducada: caducada),
      ),
    );
    return hecho == true && widget.api.account != null;
  }

  /// Antes de guardar, el sitio y la historia tienen que seguir ahí; si no,
  /// vuelve al paso que falta.
  Future<bool> _todoListo() async {
    final ruta = _b.modo == 'adjuntar' && !kIsWeb ? _archivo?.path : null;
    if (ruta != null) {
      try {
        await XFile(ruta).length();
      } catch (_) {
        if (!mounted) return false;
        _cambiar(() => _archivo = null);
      }
    }
    final fotos = await _presentes(_fotos);
    if (!mounted) return false;
    final perdidas = _fotos.length - fotos.length;
    if (perdidas > 0) {
      _fotosPerdidas += perdidas;
      _ponerFotos(fotos);
      await _irA(_pasoDeHistoria);
      return false;
    }
    if (!_sitioListo) {
      setState(() => _intentoSitio = true);
      await _irA(_pasoDeSitio);
      return false;
    }
    if (_b.cosa == null) {
      setState(() => _intentoCosa = true);
      await _irA(_pasoDeCosa);
      return false;
    }
    if (!_historiaLista) {
      setState(() => _intentoHistoria = true);
      await _irA(_pasoDeHistoria);
      return false;
    }
    return true;
  }

  Future<void> _guardar({bool publicar = false}) async {
    if (_b.permisoDe == null || !_b.permiso) return setState(() => _intentoGuardar = true);
    if (_comprobando) return;
    _comprobando = true;
    final listo = await _todoListo();
    _comprobando = false;
    if (!listo) return;
    // Sin sesión se pide entrar y se sigue sin perder nada.
    if (widget.api.account == null && !await _entrar()) return;
    setState(() {
      _guardando = true;
      _errorGuardar = false;
      _motivoError = null;
      _avisoServidor = null;
    });
    final b = _b;
    final grabacion = _grabacion;
    final archivo = _archivo;
    final fotos = _fotos;
    final clave = _claveAudio;
    bool otroBorrador() => !mounted || !identical(_b, b);
    try {
      final titulo = _titulo.text.trim();
      final texto = b.modo == 'escribir' ? _texto.text.trim() : '';
      // El identificador queda en disco antes de enviar: repetir el envío no
      // crea otra historia.
      final repetida = b.enviada;
      b.enviada = true;
      await b.guardar();
      if (otroBorrador()) return;
      final punto = b.aproximado ? puntoDeZona(LatLng(b.lat!, b.lng!)) : LatLng(b.lat!, b.lng!);
      Future<StoryPin> enviar() => widget.api.putStory(
        b.id,
        title: titulo,
        body: texto,
        narratorName: _narrador.text.trim(),
        relation: _parentesco.text.trim(),
        deceased: b.fallecido,
        license: b.licencia,
        placeName: _sitio.text.trim(),
        point: punto,
        approximate: b.aproximado,
        consentBy: b.permisoDe,
        symbol: b.cosa!,
        decade: decadaDeEpoca(_epoca.text),
      );
      bool cambiada(StoryPin s) =>
          s.title.trim() != titulo ||
          (s.body ?? '').trim() != texto ||
          (s.narratorName ?? '').trim() != _narrador.text.trim() ||
          (s.narratorRelation ?? '').trim() != _parentesco.text.trim() ||
          s.narratorDeceased != b.fallecido ||
          s.license != b.licencia ||
          s.consentBy != b.permisoDe ||
          s.symbol != b.cosa ||
          s.decade != decadaDeEpoca(_epoca.text) ||
          s.placeName.trim() != _sitio.text.trim() ||
          s.approximate != b.aproximado ||
          (s.point.latitude - punto.latitude).abs() > 1e-6 ||
          (s.point.longitude - punto.longitude).abs() > 1e-6 ||
          (clave != null && s.hasAudio && b.audioIntentado != null && clave != b.audioIntentado);
      var creada = await enviar();
      if (otroBorrador()) return;
      if (repetida && clave == null && creada.hasAudio) {
        // Ahora va escrita y la voz ya se había subido: no puede quedarse.
        await widget.api.deleteStory(creada.id);
        if (otroBorrador()) return;
        _separar(b);
        return await _guardar(publicar: publicar);
      }
      // Una publicada no admite cambios: se retira, se corrige y se vuelve a publicar.
      if (repetida && creada.published && cambiada(creada)) {
        await widget.api.withdraw(creada.id);
        if (otroBorrador()) return;
        creada = await enviar();
        if (otroBorrador()) return;
      }
      final Object? audio = switch (b.modo) {
        'grabar' => grabacion,
        'adjuntar' => archivo,
        _ => null,
      };
      // Publicada y con audio es que un intento anterior ya terminó.
      if (audio != null && clave != b.audioSubido && !(creada.published && creada.hasAudio)) {
        if (b.modo == 'grabar') {
          b.audioIntentado = clave;
          await b.guardar();
          if (otroBorrador()) return;
          creada = await widget.api.uploadAudio(creada.id, grabacion!.nombre, grabacion.bytes);
          if (otroBorrador()) return;
          if (creada.hasAudio) await Duraciones.guardar(creada.mediaUrls.first, grabacion.duracion);
        } else {
          final bytes = await archivo!.readAsBytes();
          if (otroBorrador()) return;
          b.audioIntentado = clave;
          await b.guardar();
          if (otroBorrador()) return;
          creada = await widget.api.uploadAudio(creada.id, archivo.name, bytes);
        }
        if (otroBorrador()) return;
        b.audioSubido = clave;
      }
      // Una foto de un intento anterior que se ha quitado no puede quedarse arriba.
      for (final id in b.fotosQuitadas) {
        try {
          await widget.api.deletePhoto(id);
        } on ApiException catch (e) {
          if (e.status != 404) rethrow;
        }
        if (otroBorrador()) return;
      }
      b.fotosQuitadas = const [];
      for (final (i, foto) in fotos.indexed) {
        if (creada.fotos.any((f) => f.id == foto.id)) continue;
        final bytes = await foto.leer();
        if (otroBorrador()) return;
        try {
          creada = await widget.api.putPhoto(creada.id, foto.id, bytes);
        } on ApiException catch (e) {
          if (e.status != 413 && e.status != 422) rethrow;
          throw ApiException('Foto ${i + 1}: ${e.message}', status: e.status);
        }
        if (otroBorrador()) return;
      }
      if (creada.withdrawn) {
        creada = await widget.api.restoreStory(creada.id);
        if (otroBorrador()) return;
      }
      // Si pasó el filtro ya está publicada; si no, quien modera puede publicarla.
      if (publicar && !creada.published && (widget.api.account?.canModerate ?? false)) {
        creada = await widget.api.publish(creada.id);
        if (otroBorrador()) return;
      }
      final publica = creada.published;
      _guardado?.cancel();
      await Borrador.borrar();
      if (b.modo == 'grabar' && creada.hasAudio) unawaited(borrarGrabacion(grabacion?.ruta));
      unawaited(borrarFotos(fotos));
      if (!mounted || otroBorrador()) return;
      _fotos = const [];
      b.fotos = const [];
      HapticFeedback.mediumImpact();
      setState(() {
        _creada = creada;
        _publicada = publica;
        _paso = _pasoHecho;
      });
      if (_desplazamiento.hasClients) _desplazamiento.jumpTo(0);
      if (publica) mostrarNotificacion(context, 'Publicada. Ya está en el mapa.');
    } on ApiException catch (e) {
      if (!mounted || otroBorrador()) return;
      final estado = e.status ?? 0;
      if (e.message.contains('caducado') || widget.api.account == null) {
        final otraVez = await confirmar(
          context,
          titulo: 'Tu sesión ha caducado',
          mensaje: 'Entra otra vez para guardarla. No perderás nada de lo que has grabado o escrito.',
          si: 'Entrar otra vez',
        );
        // Con `await`, el `finally` no da por terminado el envío que se repite.
        if (otraVez && await _entrar(caducada: true)) await _guardar(publicar: publicar);
      } else if (estado == 404 || estado == 410) {
        final nueva = await confirmar(
          context,
          titulo: 'Esta historia ya no está',
          mensaje: 'Se borró o se empezó con otra cuenta. Aquí sigue todo lo que llevas: puedes guardarla como nueva.',
          si: 'Guardarla como nueva',
        );
        if (otroBorrador()) return;
        if (!nueva) return setState(() => _errorGuardar = true);
        _separar(b);
        await _guardar(publicar: publicar);
      } else {
        setState(() {
          _errorGuardar = true;
          _motivoError = e.status == 413 ? e.message : e.motivo;
          _avisoServidor = estado >= 400 && estado < 500 ? e.message : null;
        });
      }
    } catch (_) {
      if (!otroBorrador()) setState(() => _errorGuardar = true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Sigue como otra historia: ni ella ni sus fotos repiten identificador.
  void _separar(Borrador b) {
    b.comoNueva();
    _ponerFotos([for (final f in _fotos) FotoElegida(id: Borrador.nuevoId(), ruta: f.ruta, bytes: f.bytes)]);
  }

  /// Antes de que el móvil pregunte por el micrófono, una pantalla propia lo
  /// explica; si ya está dado o se negó para siempre, no hace falta.
  Future<bool> _explicarMicro() async {
    if (kIsWeb) return true;
    final estado = await widget.permisoMicro();
    if (estado != EstadoPermiso.preguntable || !mounted) return true;
    final seguir = await explicarPermiso(
      context,
      icono: LucideIcons.mic,
      titulo: 'Para grabar, la app necesita el micrófono',
      texto:
          'Solo se usa mientras grabas. Ahora tu móvil te lo preguntará: pulsa «Permitir». '
          'Si también pregunta por los avisos, permítelos: así verás que sigue grabando con el móvil bloqueado.',
    );
    if (seguir) await widget.pedirMicro();
    return seguir;
  }

  Future<void> _elegirArchivo() async {
    final archivo = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'm4a', 'wav', 'ogg', 'aac'],
    );
    if (archivo == null || !mounted) return;
    if ((await archivo.length() ?? 0) > maxBytesAudio) {
      if (mounted) mostrarNotificacion(context, 'Ese audio pasa de 25 MB. Elige uno más corto.');
      return;
    }
    if (mounted) setState(() => _archivo = archivo);
  }

  @override
  Widget build(BuildContext context) {
    final amplio = tamano(context) == Vdl.amplio;
    final cuerpo = switch (_paso) {
      _pasoDeSitio => _pasoSitio(context),
      _pasoDeCosa => _pasoCosa(context),
      _pasoDeCuando => _pasoCuando(context),
      _pasoDeHistoria => _pasoHistoria(context),
      _pasoDeQuien => _pasoQuien(context),
      _pasoDePermiso => _pasoPermiso(context),
      _ => _hecho(context),
    };
    final pie = _paso <= _pasoDePermiso ? _pie(context) : null;
    final moderador = widget.api.account?.canModerate ?? false;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) atras();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (_paso <= _pasoDePermiso) _cabecera(context),
              Expanded(
                child: _paso == _pasoDeSitio && !amplio
                    ? cuerpo
                    : SingleChildScrollView(
                        controller: _desplazamiento,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: Padding(
                              padding: amplio
                                  ? const EdgeInsets.fromLTRB(48, 28, 48, 56)
                                  : const EdgeInsets.fromLTRB(16, 18, 16, 28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (amplio)
                                    Tarjeta(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [cuerpo, ?pie],
                                      ),
                                    )
                                  else
                                    cuerpo,
                                  if (!amplio && _paso == _pasoDePermiso && moderador) ...[
                                    const SizedBox(height: 16),
                                    BotonPlaca(
                                      etiqueta: 'Guardar y publicar en el mapa',
                                      variante: VarianteBoton.secundario,
                                      expandir: true,
                                      onPressed: _guardando ? null : () => _guardar(publicar: true),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Solo para moderadores.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context).textTheme.bodySmall!
                                          .copyWith(fontSize: 15, color: VdlColors.of(context).piedra),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: amplio ? null : pie,
      ),
    );
  }

  Widget _cabecera(BuildContext context) {
    final c = VdlColors.of(context);
    final amplio = tamano(context) == Vdl.amplio;
    return Container(
      padding: amplio ? const EdgeInsets.fromLTRB(48, 20, 48, 0) : const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: amplio
          ? null
          : BoxDecoration(
              color: c.fondo,
              border: Border(bottom: BorderSide(color: c.filete)),
            ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    // En una sola línea: con la letra al doble, la cabecera no
                    // puede quitarle el sitio al mapa.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Contar una historia',
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  EnlaceDiscreto(etiqueta: 'Salir', icono: LucideIcons.x, onPressed: _salir),
                ],
              ),
              const SizedBox(height: 6),
              BarraPasos(paso: _paso),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pie(BuildContext context) {
    final c = VdlColors.of(context);
    final amplio = tamano(context) == Vdl.amplio;
    final moderador = widget.api.account?.canModerate ?? false;
    final siguiente = _paso < _pasoDePermiso
        ? BotonPlaca(etiqueta: 'Seguir', expandir: !amplio, onPressed: _siguiente)
        : BotonPlaca(
            etiqueta: 'Guardar la historia',
            cargando: _guardando ? 'Guardando…' : null,
            expandir: !amplio,
            onPressed: () => _guardar(),
          );
    final atras = _paso > 1
        ? BotonPlaca(
            etiqueta: 'Atrás',
            icono: LucideIcons.arrowLeft,
            variante: VarianteBoton.secundario,
            onPressed: _guardando ? null : () => _irA(_paso - 1),
          )
        : null;
    final fila = Row(
      children: [
        ?atras,
        if (atras != null) const SizedBox(width: 10),
        if (amplio) ...[
          const Spacer(),
          if (_paso == _pasoDePermiso && moderador) ...[
            BotonPlaca(
              etiqueta: 'Guardar y publicar en el mapa',
              variante: VarianteBoton.secundario,
              onPressed: _guardando ? null : () => _guardar(publicar: true),
            ),
            const SizedBox(width: 10),
          ],
          siguiente,
        ] else
          Expanded(child: siguiente),
      ],
    );
    if (amplio) {
      return Container(
        margin: const EdgeInsets.only(top: 28),
        padding: const EdgeInsets.only(top: 16),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.filete)),
        ),
        child: fila,
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: c.superficie,
        border: Border(top: BorderSide(color: c.filete)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: fila),
      ),
    );
  }

  // ---- Paso 1: Sitio ----

  /// Guarda como sitio el centro del mapa, si está lo bastante cerca para
  /// distinguir la calle.
  void _fijar() {
    final camara = _mapa.camera;
    final centro = camara.zoom >= _zoomMinimo ? camara.center : null;
    _cambiar(() {
      _b
        ..lat = centro?.latitude
        ..lng = centro?.longitude;
    });
  }

  void _yaNoEsAMano() {
    _porFijar?.cancel();
    _movidoAMano = false;
  }

  void _pararYFijar() {
    _vuelo.stop();
    final centro = _mapa.camera.center;
    final zoom = _mapa.camera.zoom;
    // flutter_map solo corta la inercia si el controlador mueve de verdad la
    // cámara: un paso mínimo y vuelta.
    _mapa.move(LatLng(centro.latitude + 1e-9, centro.longitude), zoom);
    _mapa.move(centro, zoom);
    _yaNoEsAMano();
    _fijar();
  }

  void _mover(LatLng centro, double zoom) {
    _vuelo.stop();
    _mapa.move(centro, zoom);
    _yaNoEsAMano();
    _fijar();
  }

  void _tocar(LatLng p) {
    _vuelo.stop();
    _yaNoEsAMano();
    final camara = _mapa.camera;
    final zoom = camara.zoom < _zoomMinimo ? (_b.aproximado ? 13.0 : 17.0) : camara.zoom;
    _cambiar(() {
      _b
        ..lat = p.latitude
        ..lng = p.longitude;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _mapa.move(p, zoom);
      return;
    }
    _viaje = (desde: camara.center, hasta: p, zoomDesde: camara.zoom, zoomHasta: zoom);
    _vuelo.forward(from: 0);
  }

  void _volar() {
    final v = _viaje;
    if (v == null || _paso != _pasoDeSitio) return;
    final t = curvaVdl.transform(_vuelo.value);
    _mapa.move(
      LatLng(
        v.desde.latitude + (v.hasta.latitude - v.desde.latitude) * t,
        v.desde.longitude + (v.hasta.longitude - v.desde.longitude) * t,
      ),
      v.zoomDesde + (v.zoomHasta - v.zoomDesde) * t,
    );
  }

  void _centrar(LatLng punto) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _vuelo.stop();
      _yaNoEsAMano();
      try {
        _mapa.move(punto, _b.aproximado ? 13 : 17);
      } catch (_) {}
    });
  }

  Widget _mapaSitio(BuildContext context) {
    final c = VdlColors.of(context);
    final punto = _punto;
    return LayoutBuilder(
      builder: (context, medidas) => Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Mapa: muévelo hasta donde pasó la historia',
              child: FlutterMap(
                mapController: _mapa,
                options: MapOptions(
                  initialCenter: punto ?? const LatLng(40.2, -3.7),
                  initialZoom: punto == null ? 6 : (_b.aproximado ? 13 : 17),
                  backgroundColor: c.fondo,
                  cameraConstraint: limiteMundo,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                  onTap: (_, p) => _tocar(p),
                  onMapEvent: (e) {
                    if (e is MapEventMoveStart || e is MapEventDoubleTapZoomStart || e is MapEventScrollWheelZoom) {
                      _vuelo.stop();
                    }
                    if (e is MapEventMoveEnd ||
                        e is MapEventFlingAnimationEnd ||
                        e is MapEventDoubleTapZoomEnd ||
                        e is MapEventScrollWheelZoom ||
                        e.source == MapEventSource.keyboard) {
                      _fijar();
                    }
                    // Hay gestos, como el zoom con un dedo, que no avisan al
                    // terminar: se fija cuando el mapa deja de moverse.
                    if (e is MapEventWithMove &&
                        e.source != MapEventSource.mapController &&
                        e.source != MapEventSource.nonRotatedSizeChange) {
                      _movidoAMano = true;
                      _porFijar?.cancel();
                      _porFijar = Timer(const Duration(milliseconds: 200), () {
                        if (mounted && _paso == _pasoDeSitio) _fijar();
                      });
                    }
                  },
                ),
                children: [
                  if (widget.conTeselas) const FondoMapa(),
                  if (_b.aproximado && punto != null) capaZonas(context, [puntoDeZona(punto)]),
                ],
              ),
            ),
          ),
          // La punta del pin cae justo en el centro del mapa.
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: FractionalTranslation(
                  translation: const Offset(0, -0.5),
                  child: Opacity(opacity: punto == null ? 0.4 : 1, child: const PinNuevo()),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Align(alignment: Alignment.bottomLeft, child: AtribucionMapa()),
          ),
          Positioned(
            right: 14,
            bottom: 28,
            child: _ZoomMini(
              direccion: medidas.maxHeight < 260 ? Axis.horizontal : Axis.vertical,
              onZoom: (d) {
                final camara = _mapa.camera;
                _mover(camara.center, (camara.zoom + d).clamp(3.0, 18.5));
              },
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            top: 14,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: medidas.maxHeight - 14),
              child: SingleChildScrollView(
                clipBehavior: Clip.none,
                child: BuscadorLugares(
                  api: widget.api,
                  onLugar: (lugar) => _mover(lugar.point, lugar.isSettlement ? 13.5 : 17),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _datosSitio(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final destacado = letra.bodyMedium!.copyWith(fontWeight: FontWeight.w700);
    return [
      const TituloPantalla('¿Dónde pasó?'),
      const Entradilla('Mueve el mapa hasta el sitio.'),
      const SizedBox(height: 8),
      if (_punto != null)
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(LucideIcons.mapPin, size: 20, color: c.ocreTinta),
              const SizedBox(width: 6),
              Expanded(child: Text('Sitio marcado', style: destacado)),
            ],
          ),
        )
      else if (_intentoSitio)
        MensajeError(_pideAcercar)
      else
        Text(_pideAcercar, style: destacado),
      const SizedBox(height: 16),
      CampoTexto(
        etiqueta: '¿Cómo lo llamáis allí?',
        ayuda: _b.aproximado
            ? 'Pon el pueblo o el barrio, sin la calle ni el número.'
            : 'Por ejemplo: «el lavadero», «la casa de la esquina».',
        controller: _sitio,
        maximo: 160,
        error: _intentoSitio && _sitio.text.trim().isEmpty ? 'Escribe el nombre del sitio.' : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      Casilla(
        marcada: _b.aproximado,
        etiqueta: 'Mostrar solo la zona',
        descripcion: 'En el mapa saldrá un círculo de unos 800 metros. El punto exacto no se guarda.',
        onChanged: (v) {
          _cambiar(() => _b.aproximado = v);
          final camara = _mapa.camera;
          if (v && camara.zoom > 13) {
            _mover(camara.center, 13);
          } else {
            _fijar();
          }
        },
      ),
    ];
  }

  Widget _pasoSitio(BuildContext context) {
    final c = VdlColors.of(context);
    if (tamano(context) == Vdl.amplio) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(height: 460, child: _mapaSitio(context)),
          ),
          const SizedBox(height: 20),
          ..._datosSitio(context),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, medidas) {
        // Con el teclado abierto puede no caber: el mapa no baja de 160 y el
        // conjunto se desplaza.
        final alto = math.max(medidas.maxHeight, 300.0);
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: SizedBox(
            height: alto,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _mapaSitio(context)),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: math.min(alto * 0.55, alto - 160)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.superficie,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                      boxShadow: [BoxShadow(color: c.sombraBoton, offset: const Offset(0, -2), blurRadius: 12)],
                    ),
                    child: SingleChildScrollView(
                      controller: _desplazamiento,
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _datosSitio(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---- Paso 2: Cosa ----

  Widget _pasoCosa(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloPantalla('¿Qué cosa la recuerda?'),
        const Entradilla('Así se verá tu historia en el mapa.'),
        if (_intentoCosa && _b.cosa == null) ...[const SizedBox(height: 8), const MensajeError('Elige una cosa.')],
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, medidas) {
            // Con la letra grande caben menos por fila.
            final minimo = MediaQuery.textScalerOf(context).scale(76) + 8;
            final columnas = (medidas.maxWidth / minimo).floor().clamp(2, 6);
            final ancho = (medidas.maxWidth - 8 * (columnas - 1)) / columnas;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cosa in Cosa.todas)
                  SizedBox(
                    width: ancho,
                    child: PlacaPulsable(
                      onPressed: () => _cambiar(() => _b.cosa = cosa.clave),
                      seleccionado: _b.cosa == cosa.clave,
                      hunde: false,
                      radio: 16,
                      color: _b.cosa == cosa.clave ? c.acentoVelo : c.superficie,
                      borde: _b.cosa == cosa.clave ? c.acento : c.filete,
                      anchoBorde: 2.5,
                      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DibujoCosa(cosa.clave, lado: 48),
                          const SizedBox(height: 6),
                          Text(
                            cosa.nombre,
                            textAlign: TextAlign.center,
                            style: letra.bodySmall!.copyWith(height: 1.2, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ---- Paso 3: Cuándo ----

  Widget _pasoCuando(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final escrito = _epoca.text.trim();
    final ano = decadaDeEpoca(escrito);
    final elegida = ano == null ? null : ano - ano % 10;
    Widget boton(String etiqueta, bool marcada, String valor) => PlacaPulsable(
      onPressed: () => _cambiar(() => _epoca.text = valor),
      seleccionado: marcada,
      hunde: false,
      radio: 16,
      color: marcada ? c.tinta : c.superficie,
      borde: marcada ? c.tinta : c.filete,
      minimo: const Size(48, 52),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(
        etiqueta,
        textAlign: TextAlign.center,
        style: letra.labelLarge!.copyWith(fontSize: 17, height: 1.2, color: marcada ? c.superficie : c.tinta),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloPantalla('¿Cuándo pasó?'),
        const Entradilla('Más o menos vale.'),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, medidas) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in epocas)
                SizedBox(
                  width: (medidas.maxWidth - 8) / 2,
                  child: boton(decadeLabel(e)!, elegida == e, decadeLabel(e)!),
                ),
              SizedBox(width: (medidas.maxWidth - 8) / 2, child: boton('No me acuerdo', escrito.isEmpty, '')),
            ],
          ),
        ),
        const SizedBox(height: 22),
        CampoTexto(
          etiqueta: 'O escribe el año',
          opcional: true,
          ayuda: 'Por ejemplo: «1932» o «Década de 1920».',
          controller: _epoca,
          maximo: 40,
          error: escrito.isNotEmpty && escrito.length > 3 && decadaDeEpoca(escrito) == null
              ? 'No entendemos esa fecha. Prueba con el año, como «1932».'
              : null,
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }

  // ---- Paso 4: Historia ----

  Widget _pasoHistoria(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloPantalla('Cuéntala'),
        const Entradilla('Con grabarla basta. Si lo prefieres, puedes escribirla o subir una grabación que ya tengas.'),
        const SizedBox(height: 16),
        _Modos(
          modo: _b.modo,
          onModo: (m) async {
            await _grabador.currentState?.terminarSiGraba();
            if (mounted) _cambiar(() => _b.modo = m);
          },
        ),
        const SizedBox(height: 16),
        switch (_b.modo) {
          'escribir' => CampoTexto(
            etiqueta: 'La historia',
            controller: _texto,
            lineas: 8,
            onChanged: (_) => setState(() {}),
          ),
          'adjuntar' => _Adjunto(
            archivo: _archivo,
            onElegir: _elegirArchivo,
            onQuitar: () => setState(() => _archivo = null),
          ),
          _ => Grabador(
            key: _grabador,
            grabacion: _grabacion,
            onCambio: (g) => _cambiar(() {
              _grabacion = g;
              _audioPerdido = false;
            }),
            onEscribir: () => _cambiar(() => _b.modo = 'escribir'),
            antesDePedir: _explicarMicro,
            abrirAjustes: abrirAjustesApp,
          ),
        },
        if (_audioPerdido && _b.modo == 'grabar' && _grabacion == null) ...[
          const SizedBox(height: 8),
          const MensajeError('La grabación que tenías ya no está en el móvil. Vuelve a grabarla.'),
        ] else if (_intentoHistoria && !_hayHistoria) ...[
          const SizedBox(height: 8),
          const MensajeError('Falta la historia: grábala, escríbela o sube un audio.'),
        ],
        const SizedBox(height: 22),
        CampoTexto(
          etiqueta: 'Título',
          ayuda: 'Una frase que la resuma.',
          controller: _titulo,
          maximo: 180,
          error: _intentoHistoria && _titulo.text.trim().isEmpty ? 'Ponle un título.' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        SelectorFotos(fotos: _fotos, onCambio: _cambiarFotos),
        if (_fotosPerdidas > 0) ...[
          const SizedBox(height: 8),
          MensajeError(
            '${_fotosPerdidas == 1 ? 'Una foto que habías elegido ya no está' : '$_fotosPerdidas fotos que habías elegido ya no están'} aquí. '
            'Elígelas otra vez si quieres que salgan.${_b.enviada ? ' Las que ya se hubieran subido siguen en la historia.' : ''}',
          ),
        ],
      ],
    );
  }

  // ---- Paso 5: Quién ----

  Widget _pasoQuien(BuildContext context) {
    final c = VdlColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloPantalla('¿Quién la cuenta?'),
        const Entradilla('La persona que vivió la historia o que la conoce.'),
        const SizedBox(height: 18),
        if (_conocidas.isNotEmpty && widget.api.account?.id == _conocidasDe) ...[
          Text(
            'Otra historia de',
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _conocidas.take(6))
                BotonPlaca(
                  etiqueta: [p.nombre, ?p.parentesco].join('. '),
                  variante: VarianteBoton.secundario,
                  tamano: TamanoBoton.medio,
                  onPressed: () => _elegirPersona(p),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        CampoTexto(
          etiqueta: 'Nombre',
          opcional: true,
          ayuda: 'Si lo dejas vacío, aparecerá sin nombre.',
          controller: _narrador,
          maximo: 160,
          mayusculas: TextCapitalization.words,
        ),
        const SizedBox(height: 18),
        CampoTexto(
          etiqueta: '¿Qué es tuyo?',
          opcional: true,
          ayuda: 'Mi abuela, un vecino, yo mismo…',
          controller: _parentesco,
          maximo: 80,
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.only(top: 6),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.filete, width: 1.5)),
          ),
          child: Casilla(
            marcada: _b.fallecido,
            etiqueta: 'Ya ha fallecido',
            descripcion: 'En ese caso, el permiso para publicarla lo da su familia.',
            onChanged: _marcarFallecido,
          ),
        ),
      ],
    );
  }

  // ---- Paso 6: Permiso ----

  Widget _pasoPermiso(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final sinQuien = _intentoGuardar && _b.permisoDe == null;
    final sinPermiso = _intentoGuardar && _b.permisoDe != null && !_b.permiso;
    final nombre = _narrador.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloPantalla('Permiso'),
        const Entradilla('Quien cuenta la historia decide si se publica y cómo se puede usar.'),
        if (_errorGuardar) ...[
          const SizedBox(height: 14),
          Aviso(
            tono: TonoAviso.error,
            titulo: 'No se ha podido guardar',
            texto:
                _motivoError ?? _avisoServidor ?? 'Tu historia sigue aquí, no se ha perdido nada. Revisa la conexión.',
            accion: _motivoError == null
                ? BotonPlaca(
                    etiqueta: 'Volver a intentarlo',
                    variante: VarianteBoton.secundario,
                    tamano: TamanoBoton.medio,
                    onPressed: () => _guardar(),
                  )
                : BotonPlaca(
                    etiqueta: _motivoError!.contains('quien la cuenta') ? 'Corregir el nombre' : 'Corregir la historia',
                    variante: VarianteBoton.secundario,
                    tamano: TamanoBoton.medio,
                    onPressed: () => _irA(_motivoError!.contains('quien la cuenta') ? _pasoDeQuien : _pasoDeHistoria),
                  ),
          ),
        ],
        if (_b.fallecido) ...[
          const SizedBox(height: 14),
          Aviso(
            tono: TonoAviso.info,
            titulo: 'El permiso lo da la familia',
            texto:
                'Como ${nombre.isEmpty ? 'quien la cuenta' : nombre} ya ha fallecido, confirma que su familia está de acuerdo.',
          ),
        ],
        const SizedBox(height: 14),
        Text('¿Quién da el permiso?', style: letra.titleMedium),
        const SizedBox(height: 10),
        for (final (quien, titulo, detalle) in [
          if (!_b.fallecido) ('self', 'Es mi propia historia', 'La historia es mía y la cuento yo.'),
          if (!_b.fallecido) ('narrator', 'Quien la cuenta', 'Me la ha contado y me deja publicarla.'),
          ('family', 'Su familia', 'La familia de quien la cuenta está de acuerdo.'),
        ]) ...[
          OpcionLicencia(
            elegida: _b.permisoDe == quien,
            titulo: titulo,
            descripcion: detalle,
            onSelected: () => _cambiar(() => _darPermiso(quien)),
          ),
          const SizedBox(height: 10),
        ],
        if (sinQuien) const MensajeError('Elige quién da el permiso.'),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: c.superficie,
            border: Border.all(color: sinPermiso ? c.peligro : c.borde, width: 2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Casilla(
            marcada: _b.permiso,
            etiqueta: switch (_b.permisoDe) {
              'self' => 'Quiero publicar mi historia',
              'family' => 'Su familia me ha dado permiso para publicarla',
              _ => 'Quien la cuenta me ha dado permiso para publicarla',
            },
            descripcion: 'Es obligatorio. Sin permiso, la historia no se puede guardar.',
            error: sinPermiso ? 'Marca la casilla para confirmar el permiso.' : null,
            onChanged: (v) => _cambiar(() => _b.permiso = v),
          ),
        ),
        const SizedBox(height: 22),
        Semantics(
          header: true,
          child: Text(
            '¿Cómo se puede usar?',
            style: letra.bodyMedium!.copyWith(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 10),
        for (final (licencia, recomendada) in [('CC-BY-SA-4.0', true), ('CC-BY-4.0', false), ('CC0-1.0', false)]) ...[
          OpcionLicencia(
            elegida: _b.licencia == licencia,
            titulo: '${licenciaLlana(licencia).nombre}${recomendada ? ' (recomendada)' : ''}',
            sigla: licenseLabel(licencia),
            descripcion: licenciaLlana(licencia).detalle,
            onSelected: () => _cambiar(() => _b.licencia = licencia),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ---- Hecho ----

  Widget _hecho(BuildContext context) {
    final c = VdlColors.of(context);
    final amplio = tamano(context) == Vdl.amplio;
    final creada = _creada;
    final botones = [
      BotonPlaca(
        etiqueta: 'Ver lo que he dejado',
        icono: LucideIcons.listChecks,
        expandir: !amplio,
        onPressed: () async {
          await _otra();
          widget.onVerLoHecho();
        },
      ),
      BotonPlaca(
        etiqueta: 'Contar otra historia',
        variante: VarianteBoton.secundario,
        expandir: !amplio,
        onPressed: _otra,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: amplio ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: amplio ? Alignment.centerLeft : Alignment.center,
            child: Sello(_publicada ? EstadoSello.publicada : EstadoSello.enRevision, grande: true),
          ),
          const SizedBox(height: 18),
          const TituloPantalla('Gracias. Tu historia está guardada.'),
          const SizedBox(height: 10),
          Text(
            _publicada ? 'Ya está en el mapa. Cualquiera puede verla y escucharla.' : 'Antes de publicarla la mirará una persona del equipo. Mientras tanto, puedes corregirla desde tu cuenta.',
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: c.piedra),
          ),
          if (!_publicada && AvisosPush.instancia != null) PreguntaAvisos(avisos: AvisosPush.instancia!),
          if (creada != null) ...[
            const SizedBox(height: 18),
            FichaHistoria.de(
              creada,
              sello: _publicada ? null : EstadoSello.enRevision,
              onTap: () => openStory(context, creada),
            ),
          ],
          const SizedBox(height: 22),
          if (amplio)
            Wrap(spacing: 10, runSpacing: 10, children: botones)
          else
            Column(children: [botones[0], const SizedBox(height: 10), botones[1]]),
        ],
      ),
    );
  }
}

/// Barra de pasos: «Paso 2 de 6: Cosa».
class BarraPasos extends StatelessWidget {
  const BarraPasos({super.key, required this.paso});

  final int paso;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final texto = 'Paso $paso de ${_nombresPaso.length}: ${_nombresPaso[paso - 1]}';
    return Semantics(
      label: texto,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(texto, style: registro.copyWith(fontSize: 16, color: c.tinta)),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 1; i <= _nombresPaso.length; i++) ...[
                if (i > 1) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: i <= paso ? c.acento : c.filete,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Grabar, Escribir o Subir audio.
class _Modos extends StatelessWidget {
  const _Modos({required this.modo, required this.onModo});

  final String modo;
  final ValueChanged<String> onModo;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    const modos = [
      ('grabar', 'Grabar', LucideIcons.mic),
      ('escribir', 'Escribir', LucideIcons.penLine),
      ('adjuntar', 'Subir audio', LucideIcons.paperclip),
    ];
    return Semantics(
      container: true,
      label: 'Cómo la cuentas',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: c.borde, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children:
                [
                  for (final (id, nombre, icono) in modos)
                    Expanded(
                      child: Semantics(
                        inMutuallyExclusiveGroup: true,
                        checked: modo == id,
                        child: PlacaPulsable(
                          onPressed: () => onModo(id),
                          hunde: false,
                          radio: 0,
                          seleccionado: modo == id,
                          color: modo == id ? c.acento : c.superficie,
                          minimo: const Size(48, 64),
                          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                          child: DecoratedBox(
                            decoration: const BoxDecoration(),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(icono, size: 22, color: modo == id ? c.sobreAcento : c.tinta),
                                const SizedBox(height: 2),
                                Text(
                                  nombre,
                                  textAlign: TextAlign.center,
                                  style: letra.bodySmall!.copyWith(
                                    height: 1.2,
                                    fontWeight: modo == id ? FontWeight.w700 : FontWeight.w600,
                                    color: modo == id ? c.sobreAcento : c.tinta,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ].fold<List<Widget>>([], (lista, w) {
                  if (lista.isNotEmpty) lista.add(Container(width: 2, color: c.borde));
                  return lista..add(w);
                }),
          ),
        ),
      ),
    );
  }
}

class _Adjunto extends StatelessWidget {
  const _Adjunto({required this.archivo, required this.onElegir, required this.onQuitar});

  final PlatformFile? archivo;
  final VoidCallback onElegir;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final elegido = archivo;
    if (elegido != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.superficie,
          border: Border.all(color: c.borde, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.fileHeadphone, size: 28, color: c.tinta),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(elegido.name, style: letra.bodyMedium!.copyWith(fontWeight: FontWeight.w700)),
                  Text(
                    'Listo para subir',
                    style: registro.copyWith(fontWeight: FontWeight.w400, color: c.piedra),
                  ),
                ],
              ),
            ),
            BotonCuadrado(etiqueta: 'Quitar el archivo', icono: LucideIcons.x, onPressed: onQuitar),
          ],
        ),
      );
    }
    return CustomPaint(
      painter: BordeSello(color: c.tinta, discontinuo: true, radio: 14),
      child: PlacaPulsable(
        onPressed: onElegir,
        hunde: false,
        radio: 14,
        color: c.superficie,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 26),
        child: Column(
          children: [
            Icon(LucideIcons.paperclip, size: 30, color: c.tinta),
            const SizedBox(height: 6),
            Text('Elegir un archivo de audio', style: letra.bodyMedium!.copyWith(fontWeight: FontWeight.w700)),
            Text('MP3, M4A, WAV u OGG. Hasta 25 MB.', style: letra.bodySmall!.copyWith(color: c.piedra)),
          ],
        ),
      ),
    );
  }
}

class _ZoomMini extends StatelessWidget {
  const _ZoomMini({required this.direccion, required this.onZoom});

  final Axis direccion;
  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    Widget boton(String etiqueta, IconData icono, double paso) => DecoratedBox(
      decoration: BoxDecoration(color: c.superficie, shape: BoxShape.circle, boxShadow: [sombraPlaca(c)]),
      child: Tooltip(
        message: etiqueta,
        excludeFromSemantics: true,
        child: PlacaPulsable(
          onPressed: () => onZoom(paso),
          etiqueta: etiqueta,
          radio: 24,
          minimo: const Size(48, 48),
          child: Icon(icono, size: 24, color: c.tinta),
        ),
      ),
    );
    return Flex(
      direction: direccion,
      mainAxisSize: MainAxisSize.min,
      children: [
        boton('Acercar', LucideIcons.plus, 1),
        const SizedBox(width: 8, height: 8),
        boton('Alejar', LucideIcons.minus, -1),
      ],
    );
  }
}
