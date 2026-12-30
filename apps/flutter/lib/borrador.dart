import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/ui/zona.dart';

/// Lo que lleva escrito el asistente «Contar», guardado en el dispositivo en
/// cada paso para no perder nada si se cierra la app.
class Borrador {
  Borrador({
    String? id,
    this.lat,
    this.lng,
    this.sitio = '',
    this.modo = 'grabar',
    this.titulo = '',
    this.cosa,
    this.epoca = '',
    this.texto = '',
    this.narrador = '',
    this.parentesco = '',
    this.fallecido = false,
    this.permiso = false,
    this.licencia = 'CC-BY-SA-4.0',
    this.paso = 1,
    this.audioRuta,
    this.audioSegundos,
    this.aproximado = false,
    this.permisoDe,
    this.fotos = const [],
    this.fotosQuitadas = const [],
    this.enviada = false,
    this.audioIntentado,
    this.audioSubido,
  }) : id = id ?? nuevoId();

  /// Identificador (uuid v4) con el que se guarda la historia, el mismo en cada reintento.
  String id;

  /// Ya se ha mandado alguna vez, llegara o no la respuesta: puede estar publicada.
  bool enviada;

  /// Las que se quitaron después de mandarla: puede que ya estén en el servidor.
  List<String> fotosQuitadas;

  /// Qué audio se intentó subir la última vez y cuál llegó seguro.
  String? audioIntentado;
  String? audioSubido;

  /// Para guardarla como otra historia, sin nada de lo que ya se mandó.
  void comoNueva() {
    id = nuevoId();
    enviada = false;
    fotosQuitadas = const [];
    audioIntentado = audioSubido = null;
  }

  static String nuevoId() {
    final azar = math.Random.secure();
    final b = List<int>.generate(16, (_) => azar.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  double? lat;
  double? lng;
  String sitio;

  /// «grabar», «escribir» o «adjuntar».
  String modo;
  String titulo;

  /// Con qué cosa se verá en el mapa.
  String? cosa;
  String epoca;
  String texto;
  String narrador;
  String parentesco;
  bool fallecido;
  bool permiso;
  String licencia;
  int paso;

  /// En el móvil, la grabación ya hecha sigue en disco.
  String? audioRuta;
  int? audioSegundos;

  /// En el mapa solo se enseña la zona.
  bool aproximado;

  /// Quién da el permiso: «self», «narrator» o «family».
  String? permisoDe;

  List<({String id, String? ruta})> fotos;

  static const _clave = 'borrador_contar';

  bool get vacio =>
      lat == null &&
      sitio.trim().isEmpty &&
      titulo.trim().isEmpty &&
      texto.trim().isEmpty &&
      audioRuta == null &&
      fotos.isEmpty;

  /// Como mucho tiene el sitio: no hay historia a medias por la que preguntar.
  bool get sinContar =>
      [titulo, texto, epoca, narrador, parentesco].every((t) => t.trim().isEmpty) &&
      cosa == null &&
      audioRuta == null &&
      audioSegundos == null &&
      fotos.isEmpty;

  LatLng? get _puntoGuardado {
    if (lat == null || lng == null) return null;
    final p = LatLng(lat!, lng!);
    return aproximado ? puntoDeZona(p) : p;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'lat': _puntoGuardado?.latitude,
    'lng': _puntoGuardado?.longitude,
    'sitio': sitio,
    'modo': modo,
    'titulo': titulo,
    'cosa': cosa,
    'epoca': epoca,
    'texto': texto,
    'narrador': narrador,
    'parentesco': parentesco,
    'fallecido': fallecido,
    'permiso': permiso,
    'licencia': licencia,
    'paso': paso,
    'audioRuta': audioRuta,
    'audioSegundos': audioSegundos,
    'aproximado': aproximado,
    'permisoDe': permisoDe,
    'fotos': [
      for (final f in fotos) {'id': f.id, 'ruta': f.ruta},
    ],
    'fotosQuitadas': fotosQuitadas,
    'enviada': enviada,
    'audioIntentado': audioIntentado,
    'audioSubido': audioSubido,
  };

  factory Borrador.fromJson(Map<String, dynamic> j) => Borrador(
    id: j['id'] as String?,
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
    sitio: j['sitio'] as String? ?? '',
    modo: j['modo'] as String? ?? 'grabar',
    titulo: j['titulo'] as String? ?? '',
    cosa: j['cosa'] as String?,
    epoca: j['epoca'] as String? ?? '',
    texto: j['texto'] as String? ?? '',
    narrador: j['narrador'] as String? ?? '',
    parentesco: j['parentesco'] as String? ?? '',
    fallecido: j['fallecido'] as bool? ?? false,
    permiso: j['permiso'] as bool? ?? false,
    licencia: j['licencia'] as String? ?? 'CC-BY-SA-4.0',
    // Uno guardado antes de que hubiera cosas sigue por elegir la suya.
    paso: j.containsKey('cosa') ? (j['paso'] as int? ?? 1).clamp(1, 6) : math.min(j['paso'] as int? ?? 1, 2),
    audioRuta: j['audioRuta'] as String?,
    audioSegundos: j['audioSegundos'] as int?,
    aproximado: j['aproximado'] as bool? ?? false,
    permisoDe: j['permisoDe'] as String?,
    fotos: [
      for (final f in j['fotos'] as List<dynamic>? ?? [])
        (id: (f as Map<String, dynamic>)['id'] as String, ruta: f['ruta'] as String?),
    ],
    fotosQuitadas: (j['fotosQuitadas'] as List<dynamic>? ?? []).cast<String>(),
    enviada: j['enviada'] as bool? ?? false,
    audioIntentado: j['audioIntentado'] as String?,
    audioSubido: j['audioSubido'] as String?,
  );

  static Future<Borrador?> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(_clave);
      if (texto == null) return null;
      final borrador = Borrador.fromJson(jsonDecode(texto) as Map<String, dynamic>);
      return borrador.vacio ? null : borrador;
    } catch (_) {
      return null;
    }
  }

  Future<void> guardar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, jsonEncode(toJson()));
  }

  static Future<void> borrar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_clave);
  }

  static final olvidos = ValueNotifier<int>(0);

  static Future<void> olvidar() async {
    await borrar();
    olvidos.value++;
  }
}

/// «Años 50», «década de 1920», «1958» o «en el 68» → el año que entiende la
/// API. Si no se entiende, no se manda.
int? decadaDeEpoca(String texto) {
  final t = texto.toLowerCase();
  // «Antes de 1940» no es 1940.
  final antes = RegExp(r'\bantes de').hasMatch(t) ? 1 : 0;
  final completo = RegExp(r'\b(1\d{3}|20\d\d)\b').firstMatch(t);
  if (completo != null) return math.max(1000, int.parse(completo.group(1)!) - antes);
  final corto = RegExp(r"(?:años|anos|año|en el|del)\s*'?(\d0|\d\d)\b").firstMatch(t);
  if (corto != null) return 1900 + int.parse(corto.group(1)!) - antes;
  return null;
}
