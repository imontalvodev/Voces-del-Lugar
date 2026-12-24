import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/duraciones.dart';

const _apiBaseOverride = String.fromEnvironment('API_BASE');

/// Puerto en el que escucha la API cuando no se indica `API_BASE`.
const apiPort = 8001;

/// Sin `API_BASE`, la app web busca la API en la misma máquina que la sirve:
/// por HTTP en el puerto de la API; por HTTPS en el mismo origen, detrás del
/// proxy que sirve la app (el navegador no deja mezclar HTTPS con HTTP).
String defaultApiBase(Uri page) {
  if (page.scheme == 'https' && page.host.isNotEmpty) return page.origin;
  if (page.scheme == 'http' && page.host.isNotEmpty) return 'http://${page.host}:$apiPort';
  return 'http://localhost:$apiPort';
}

/// `API_BASE=origin` deja la API en la misma dirección que sirve la app, que es
/// lo que pasa detrás de un proxy en el que la web y `/api` comparten puerto.
String resolveApiBase(String override, Uri page) {
  if (override == 'origin') return page.origin;
  return override.isNotEmpty ? override : defaultApiBase(page);
}

final String apiBase = resolveApiBase(_apiBaseOverride, Uri.base);

class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;

  /// Código HTTP, si la API llegó a responder.
  final int? status;

  /// Lo que la API no dejó guardar y por qué, dicho para quien escribe (422).
  String? get motivo => status == 422 ? message : null;
  @override
  String toString() => message;
}

class ContrasenaCambiada extends ApiException {
  ContrasenaCambiada() : super('Contraseña cambiada. Ya puedes entrar con ella.');
}

class Account {
  Account({required this.token, required this.displayName, required this.role, required this.email, this.id = ''});
  final String token;
  final String id;
  final String displayName;
  final String role;
  final String email;
  bool get canModerate => role == 'admin' || role == 'curator';
}

class Foto {
  Foto({required this.id, required this.url});

  final String id;
  final String url;
}

class Persona {
  Persona({required this.id, required this.nombre, this.parentesco, this.fallecido = false, this.historias = const []});

  final String id;
  final String nombre;
  final String? parentesco;
  final bool fallecido;
  final List<StoryPin> historias;

  factory Persona.fromJson(Map<String, dynamic> json) => Persona(
    id: json['id'] as String,
    nombre: json['name'] as String,
    parentesco: json['relation'] as String?,
    fallecido: json['deceased'] as bool? ?? false,
    historias: [
      for (final row in json['stories'] as List<dynamic>? ?? []) StoryPin.fromJson(row as Map<String, dynamic>),
    ],
  );
}

class PersonaConocida {
  PersonaConocida({
    required this.id,
    required this.nombre,
    this.parentesco,
    this.fallecido = false,
    this.historias = 0,
  });

  final String id;
  final String nombre;
  final String? parentesco;
  final bool fallecido;
  final int historias;

  factory PersonaConocida.fromJson(Map<String, dynamic> json) => PersonaConocida(
    id: json['id'] as String,
    nombre: json['name'] as String,
    parentesco: json['relation'] as String?,
    fallecido: json['deceased'] as bool? ?? false,
    historias: json['stories'] as int? ?? 0,
  );
}

class StoryPin {
  StoryPin({
    required this.id,
    required this.title,
    required this.body,
    required this.narratorName,
    required this.license,
    required this.status,
    this.reviewReason,
    this.symbol = 'libro',
    required this.placeId,
    required this.placeName,
    required this.point,
    required this.mediaUrls,
    this.fotos = const [],
    this.personId,
    this.authorId = '',
    this.narratorRelation,
    this.decade,
    this.number,
    this.authorName,
    this.narratorDeceased = false,
    this.audioSeconds,
    this.createdAt,
    this.approximate = false,
    this.consentBy,
    this.denuncias = const [],
  });

  final String id;
  final String title;
  final String? body;
  final String? narratorName;
  final String license;
  final String status;

  /// Por qué sigue en revisión (`awaiting_media`, `link`, `contact`,
  /// `language`, `many`, `unpublished`), o nada.
  final String? reviewReason;

  /// La cosa con la que se ve en el mapa: una clave de `Cosa`.
  final String symbol;
  final String placeId;
  final String placeName;
  final LatLng point;
  final List<String> mediaUrls;
  final List<Foto> fotos;
  final String? personId;
  final String authorId;
  final String? narratorRelation;

  /// Año aproximado de lo que se cuenta, si quien la subió lo dijo.
  final int? decade;

  /// Número de ficha («Nº 0142»). Puede faltar si la API aún no lo da.
  final int? number;

  /// Nombre de la cuenta que la subió: «Recogida por».
  final String? authorName;
  final bool narratorDeceased;

  /// Duración del primer audio, si la API la sabe.
  final int? audioSeconds;

  /// Duración del primer audio: la de la API o, si no, la medida aquí.
  int? get segundosAudio => audioSeconds ?? (hasAudio ? Duraciones.de(mediaUrls.first) : null);
  final DateTime? createdAt;

  /// El punto es solo la zona: el exacto no se guardó.
  final bool approximate;

  /// Quién dio el permiso: `self`, `narrator` o `family`.
  final String? consentBy;

  final List<({String motivo, String? detalle})> denuncias;

  /// La retiró quien la contó.
  bool get withdrawn => reviewReason == 'withdrawn';

  bool get hasAudio => mediaUrls.isNotEmpty;

  bool get published => status == 'published';
  bool get pending => status == 'pending_review';

  factory StoryPin.fromJson(Map<String, dynamic> json) {
    final place = json['place'] as Map<String, dynamic>;
    final media = (json['media'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    final audios = [
      for (final item in media)
        if ((item['media_type'] ?? 'audio') == 'audio') item,
    ];
    return StoryPin(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String?,
      narratorName: json['narrator_name'] as String?,
      license: json['license'] as String,
      status: json['status'] as String,
      reviewReason: json['review_reason'] as String?,
      symbol: json['symbol'] as String? ?? 'libro',
      placeId: place['id'] as String,
      placeName: place['name'] as String,
      point: LatLng((place['latitude'] as num).toDouble(), (place['longitude'] as num).toDouble()),
      mediaUrls: [for (final item in audios) '$apiBase${item['url']}'],
      fotos: [
        for (final item in media)
          if (item['media_type'] == 'photo') Foto(id: item['id'] as String, url: '$apiBase${item['url']}'),
      ],
      personId: json['person_id'] as String?,
      authorId: json['author_id'] as String? ?? '',
      narratorRelation: json['narrator_relation'] as String?,
      decade: json['decade_approx'] as int?,
      number: json['number'] as int?,
      authorName: json['author_name'] as String?,
      narratorDeceased: json['narrator_deceased'] as bool? ?? false,
      audioSeconds: audios.isEmpty ? null : audios.first['duration_seconds'] as int?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      approximate: place['approximate'] as bool? ?? false,
      consentBy: json['consent_by'] as String?,
      denuncias: [
        for (final item in json['reports'] as List<dynamic>? ?? [])
          (motivo: (item as Map<String, dynamic>)['reason'] as String, detalle: item['detail'] as String?),
      ],
    );
  }
}

/// Un lugar que devuelve la búsqueda por nombre.
class PlaceHit {
  PlaceHit({required this.label, required this.latitude, required this.longitude, this.kind});

  final String label;
  final double latitude;
  final double longitude;

  /// Qué es según OpenStreetMap: city, town, village, province…
  final String? kind;

  static const _settlements = {
    'city',
    'town',
    'village',
    'hamlet',
    'suburb',
    'quarter',
    'neighbourhood',
    'municipality',
  };

  bool get isSettlement => _settlements.contains(kind);

  /// Cómo se dice en castellano, o vacío si no hace falta aclararlo.
  String get kindLabel => switch (kind) {
    'city' => 'Ciudad',
    'town' || 'village' || 'municipality' => 'Pueblo',
    'hamlet' => 'Aldea',
    'suburb' || 'quarter' || 'neighbourhood' => 'Barrio',
    'province' => 'Provincia',
    'state' => 'Comunidad',
    'county' => 'Comarca',
    'country' => 'País',
    _ => '',
  };

  LatLng get point => LatLng(latitude, longitude);

  /// Nominatim da la dirección entera; la primera parte es el nombre del sitio.
  String get name => label.split(',').first.trim();

  /// El resto, recortado: municipio, provincia, país.
  String get context {
    final parts = label.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.length <= 1) return '';
    return parts.skip(1).take(3).join(', ');
  }

  factory PlaceHit.fromJson(Map<String, dynamic> json) {
    return PlaceHit(
      label: json['label'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      kind: json['kind'] as String?,
    );
  }
}

/// Nominatim devuelve a veces el mismo nombre dos veces (la provincia y la
/// ciudad de Soria). Se queda uno por nombre, mejor el que es un pueblo o una
/// ciudad, que es a donde quiere ir casi todo el mundo.
List<PlaceHit> distinctPlaces(List<PlaceHit> hits) {
  final byLabel = <String, PlaceHit>{};
  for (final hit in hits) {
    final current = byLabel[hit.label];
    if (current == null || (!current.isSettlement && hit.isSettlement)) byLabel[hit.label] = hit;
  }
  return byLabel.values.toList();
}

/// Una sola farola por lugar: si un sitio tiene varias historias, queda la primera.
List<StoryPin> onePinPerPlace(List<StoryPin> stories) {
  final seen = <String>{};
  return [
    for (final story in stories)
      if (seen.add(story.placeId)) story,
  ];
}

/// El backend solo acepta audio si el tipo viene declarado; sin esto el
/// fichero llega como application/octet-stream y lo rechaza.
MediaType audioType(String filename) {
  final extension = filename.split('.').last.toLowerCase();
  return switch (extension) {
    'mp3' => MediaType('audio', 'mpeg'),
    'm4a' || 'mp4' => MediaType('audio', 'mp4'),
    'aac' => MediaType('audio', 'aac'),
    'wav' => MediaType('audio', 'wav'),
    'webm' => MediaType('audio', 'webm'),
    'ogg' || 'opus' => MediaType('audio', 'ogg'),
    _ => MediaType('application', 'octet-stream'),
  };
}

/// Qué avisos quiere recibir la cuenta.
class PrefsAvisos {
  const PrefsAvisos({required this.lomio, required this.porRevisar});

  /// Cuando se publica o se rechaza lo que ha dejado.
  final bool lomio;

  /// Cuando hay historias por revisar (solo llega a quien modera).
  final bool porRevisar;

  factory PrefsAvisos.fromJson(Map<String, dynamic> json) =>
      PrefsAvisos(lomio: json['notify_own'] as bool, porRevisar: json['notify_review'] as bool);
}

/// Un sitio del que la cuenta quiere saber lo nuevo que se publica cerca.
class SitioVigilado {
  const SitioVigilado({required this.id, required this.nombre, required this.punto, required this.radio});

  final String id;
  final String nombre;
  final LatLng punto;

  /// Metros alrededor del punto.
  final int radio;

  factory SitioVigilado.fromJson(Map<String, dynamic> json) => SitioVigilado(
    id: json['id'] as String,
    nombre: json['name'] as String,
    punto: LatLng((json['latitude'] as num).toDouble(), (json['longitude'] as num).toDouble()),
    radio: json['radius_m'] as int,
  );
}

class VocesApi {
  VocesApi({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  Account? account;

  /// La última sesión se cerró porque caducó (no porque se saliera a mano):
  /// Cuenta lo dice al pedir entrar otra vez.
  bool sesionCaducada = false;

  /// Sube cada vez que algo cambia en el archivo (historia nueva, publicada,
  /// corregida, retirada) o en la sesión. Las páginas lo escuchan para recargar.
  final changes = ValueNotifier<int>(0);
  Timer? _pending;

  void _touched() {
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 60), () => changes.value++);
  }

  bool owns(StoryPin story) => account != null && account!.id.isNotEmpty && story.authorId == account!.id;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    if (token == null) return;
    account = Account(
      token: token,
      id: prefs.getString('user_id') ?? '',
      displayName: prefs.getString('display_name') ?? '',
      role: prefs.getString('role') ?? 'contributor',
      email: prefs.getString('email') ?? '',
    );
    // El rol pudo cambiar y el token caducar: se comprueba sin bloquear el arranque.
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final current = account;
    if (current == null) return;
    try {
      final me = await _limite(_http.get(Uri.parse('$apiBase/api/v1/auth/me'), headers: _auth));
      if (me.statusCode == 401) {
        await logout();
        return;
      }
      if (me.statusCode != 200 || account != current) return;
      await _store(current.email, current.token, jsonDecode(me.body) as Map<String, dynamic>, expected: current);
      _touched();
    } catch (_) {
      // Sin conexión se sigue con lo guardado.
    }
  }

  Future<void> register(String email, String password, String displayName) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password, 'display_name': displayName}),
      ),
    );
    _expect(response);
    await _keep(email, jsonDecode(response.body)['access_token'] as String);
  }

  Future<void> login(String email, String password) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      ),
    );
    _expect(response);
    await _keep(email, jsonDecode(response.body)['access_token'] as String);
  }

  /// Pide el código para cambiar la contraseña olvidada.
  Future<void> forgotPassword(String email) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/auth/forgot'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      ),
    );
    _expect(response);
  }

  /// Cambia la contraseña con el código recibido y deja la sesión abierta.
  Future<void> resetPassword(String email, String code, String password) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/auth/reset'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'code': code, 'password': password}),
      ),
    );
    _expect(response);
    try {
      await _keep(email, jsonDecode(response.body)['access_token'] as String);
    } catch (_) {
      throw ContrasenaCambiada();
    }
  }

  /// Borra la cuenta. Con la clave mal, la sesión sigue abierta.
  Future<void> deleteAccount(String password, {required bool keepStories}) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/auth/me/delete'),
        headers: _jsonAuth,
        body: jsonEncode({'password': password, 'keep_stories': keepStories}),
      ),
    );
    _expect(response);
    await logout();
  }

  Future<void> logout() async {
    account = null;
    final prefs = await SharedPreferences.getInstance();
    // Solo la sesión: el tamaño de letra, el borrador y el mapa se quedan.
    for (final clave in ['token', 'user_id', 'display_name', 'role', 'email']) {
      await prefs.remove(clave);
    }
    _touched();
  }

  Future<List<StoryPin>> mapStories(double west, double south, double east, double north, {int limit = 200}) async {
    final uri = Uri.parse('$apiBase/api/v1/stories/map').replace(
      queryParameters: {'west': '$west', 'south': '$south', 'east': '$east', 'north': '$north', 'limit': '$limit'},
    );
    final response = await _limite(_http.get(uri));
    _expect(response);
    final rows = jsonDecode(response.body) as List<dynamic>;
    return [for (final row in rows) StoryPin.fromJson(row as Map<String, dynamic>)];
  }

  Future<List<StoryPin>> mine() => _list('/api/v1/stories/mine', auth: true);

  /// Lo que espera revisión. Solo para quien modera.
  Future<List<StoryPin>> reviewQueue() => _list('/api/v1/stories/review', auth: true);

  Future<List<PlaceHit>> searchPlaces(String query) async {
    final uri = Uri.parse('$apiBase/api/v1/geocode').replace(queryParameters: {'q': query});
    final response = await _limite(_http.get(uri));
    _expect(response);
    final rows = jsonDecode(response.body) as List<dynamic>;
    return distinctPlaces([for (final row in rows) PlaceHit.fromJson(row as Map<String, dynamic>)]);
  }

  Future<List<StoryPin>> searchStories(String q) async {
    final uri = Uri.parse('$apiBase/api/v1/stories/search').replace(queryParameters: {'q': q});
    final response = await _limite(_http.get(uri, headers: account == null ? null : _auth));
    _expect(response);
    final rows = jsonDecode(response.body) as List<dynamic>;
    return [for (final row in rows) StoryPin.fromJson(row as Map<String, dynamic>)];
  }

  Future<Persona> person(String id) async {
    final response = await _limite(
      _http.get(Uri.parse('$apiBase/api/v1/people/$id'), headers: account == null ? null : _auth),
    );
    _expect(response);
    return Persona.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<PersonaConocida>> knownPeople() async {
    final response = await _limite(_http.get(Uri.parse('$apiBase/api/v1/people/known'), headers: _auth));
    _expect(response);
    return [
      for (final row in jsonDecode(response.body) as List<dynamic>)
        PersonaConocida.fromJson(row as Map<String, dynamic>),
    ];
  }

  /// La ficha tal como está ahora: con sesión se ven también las propias en revisión.
  Future<StoryPin> story(String id) async {
    final response = await _limite(
      _http.get(Uri.parse('$apiBase/api/v1/stories/$id'), headers: account == null ? null : _auth),
    );
    _expect(response);
    return StoryPin.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<StoryPin>> _list(String path, {bool auth = false}) async {
    final response = await _limite(_http.get(Uri.parse('$apiBase$path'), headers: auth ? _auth : null));
    _expect(response);
    final rows = jsonDecode(response.body) as List<dynamic>;
    return [for (final row in rows) StoryPin.fromJson(row as Map<String, dynamic>)];
  }

  Future<StoryPin> putStory(
    String id, {
    required String title,
    required String body,
    required String narratorName,
    required String relation,
    required bool deceased,
    required String license,
    required String placeName,
    required LatLng point,
    String symbol = 'libro',
    int? decade,
    bool approximate = false,
    String? consentBy,
  }) async {
    final response = await _limite(
      _http.put(
        Uri.parse('$apiBase/api/v1/stories/$id'),
        headers: _jsonAuth,
        body: jsonEncode({
          'title': title,
          'body': body,
          'narrator_name': narratorName.isEmpty ? null : narratorName,
          'decade_approx': ?decade,
          'narrator_relation': relation.isEmpty ? null : relation,
          'narrator_consent': true,
          'narrator_deceased': deceased,
          'license': license,
          'symbol': symbol,
          'consent_by': ?consentBy,
          'place': {
            'name': placeName,
            'place_type': 'otro',
            'latitude': point.latitude,
            'longitude': point.longitude,
            'approximate': approximate,
          },
        }),
      ),
    );
    _expect(response);
    _touched();
    return StoryPin.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Sube el audio y devuelve la historia como queda: si lo esperaba, ya publicada.
  Future<StoryPin> uploadAudio(String storyId, String filename, List<int> bytes) async {
    final request = http.MultipartRequest('POST', Uri.parse('$apiBase/api/v1/stories/$storyId/audio'));
    request.headers.addAll(_auth);
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename, contentType: audioType(filename)),
    );
    final response = await _limite(_http.send(request).then(http.Response.fromStream), _limiteAudio);
    _expect(response);
    _touched();
    return StoryPin.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<StoryPin> putPhoto(String storyId, String fotoId, List<int> bytes) async {
    final request = http.MultipartRequest('PUT', Uri.parse('$apiBase/api/v1/stories/$storyId/photos/$fotoId'));
    request.headers.addAll(_auth);
    request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'foto.jpg'));
    final response = await _limite(_http.send(request).then(http.Response.fromStream), _limiteAudio);
    _expect(response);
    _touched();
    return StoryPin.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> deletePhoto(String fotoId) async {
    final response = await _limite(_http.delete(Uri.parse('$apiBase/api/v1/media/$fotoId'), headers: _auth));
    _expect(response);
    _touched();
  }

  Future<StoryPin> publish(String storyId) => _act(storyId, 'publish');

  Future<StoryPin> reject(String storyId) => _act(storyId, 'reject');

  /// Saca una historia del mapa y la devuelve a revisión.
  Future<StoryPin> unpublish(String storyId) => _act(storyId, 'unpublish');

  /// Quien la contó la retira: deja de verla nadie más.
  Future<StoryPin> withdraw(String storyId) => _act(storyId, 'withdraw');

  /// Deshace la retirada.
  Future<StoryPin> restoreStory(String storyId) => _act(storyId, 'restore');

  /// Borra la historia del todo.
  Future<void> deleteStory(String storyId) async {
    final response = await _limite(_http.delete(Uri.parse('$apiBase/api/v1/stories/$storyId'), headers: _auth));
    _expect(response);
    _touched();
  }

  /// Avisa de un problema. Se puede sin haber entrado.
  Future<void> reportStory(String storyId, {required String reason, String? detail}) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/stories/$storyId/report'),
        headers: account == null ? const {'Content-Type': 'application/json'} : _jsonAuth,
        body: jsonEncode({'reason': reason, 'detail': ?detail}),
      ),
    );
    _expect(response);
    // Puede haberla escondido.
    _touched();
  }

  /// Quien la escribió la corrige mientras sigue en revisión.
  Future<StoryPin> updateStory(
    String storyId, {
    String? title,
    String? body,
    String? narratorName,
    String? narratorRelation,
  }) async {
    final response = await _limite(
      _http.patch(
        Uri.parse('$apiBase/api/v1/stories/$storyId'),
        headers: _jsonAuth,
        body: jsonEncode({
          'title': ?title,
          'body': ?body,
          'narrator_name': ?narratorName,
          'narrator_relation': ?narratorRelation,
        }),
      ),
    );
    _expect(response);
    _touched();
    return StoryPin.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<StoryPin> _act(String storyId, String action) async {
    final response = await _limite(_http.post(Uri.parse('$apiBase/api/v1/stories/$storyId/$action'), headers: _auth));
    _expect(response);
    _touched();
    return StoryPin.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Clave pública VAPID para apuntarse por UnifiedPush, si la API la tiene.
  Future<String?> pushConfig() async {
    final response = await _limite(_http.get(Uri.parse('$apiBase/api/v1/push/config')));
    _expect(response);
    return (jsonDecode(response.body) as Map<String, dynamic>)['vapid_public_key'] as String?;
  }

  /// Apunta este dispositivo a los avisos de la cuenta con la que se ha entrado.
  Future<void> registerDevice(Map<String, dynamic> device) async {
    final response = await _limite(
      _http.put(Uri.parse('$apiBase/api/v1/push/devices'), headers: _jsonAuth, body: jsonEncode(device)),
    );
    _expect(response);
  }

  Future<void> removeDevice(String endpoint) async {
    final response = await _limite(
      _http.delete(
        Uri.parse('$apiBase/api/v1/push/devices').replace(queryParameters: {'endpoint': endpoint}),
        headers: _auth,
      ),
    );
    _expect(response);
  }

  Future<PrefsAvisos> pushPrefs() async {
    final response = await _limite(_http.get(Uri.parse('$apiBase/api/v1/push/prefs'), headers: _auth));
    _expect(response);
    return PrefsAvisos.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<PrefsAvisos> updatePushPrefs({bool? lomio, bool? porRevisar}) async {
    final response = await _limite(
      _http.patch(
        Uri.parse('$apiBase/api/v1/push/prefs'),
        headers: _jsonAuth,
        body: jsonEncode({'notify_own': ?lomio, 'notify_review': ?porRevisar}),
      ),
    );
    _expect(response);
    return PrefsAvisos.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<SitioVigilado>> watchedPlaces() async {
    final response = await _limite(_http.get(Uri.parse('$apiBase/api/v1/push/places'), headers: _auth));
    _expect(response);
    return [
      for (final row in jsonDecode(response.body) as List<dynamic>) SitioVigilado.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<SitioVigilado> watchPlace(String name, LatLng point, {int radius = 2000}) async {
    final response = await _limite(
      _http.post(
        Uri.parse('$apiBase/api/v1/push/places'),
        headers: _jsonAuth,
        body: jsonEncode({'name': name, 'latitude': point.latitude, 'longitude': point.longitude, 'radius_m': radius}),
      ),
    );
    _expect(response);
    return SitioVigilado.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> unwatchPlace(String id) async {
    final response = await _limite(_http.delete(Uri.parse('$apiBase/api/v1/push/places/$id'), headers: _auth));
    _expect(response);
  }

  Map<String, String> get cabecerasAudio => account == null ? const {} : _auth;

  Map<String, String> get cabecerasMedios => account == null ? const {} : _auth;

  Future<Uri> audioComoDatos(String url) async {
    final response = await _limite(_http.get(Uri.parse(url), headers: cabecerasAudio), _limiteAudio);
    _expect(response);
    return Uri.dataFromBytes(
      response.bodyBytes,
      mimeType: response.headers['content-type'] ?? 'application/octet-stream',
    );
  }

  static const _limiteAudio = Duration(minutes: 10);

  Future<T> _limite<T>(Future<T> intercambio, [Duration limite = const Duration(seconds: 20)]) =>
      intercambio.timeout(limite, onTimeout: () => throw http.ClientException('Sin respuesta del servidor'));

  Map<String, String> get _auth {
    final current = account;
    if (current == null) throw ApiException('Entra en tu cuenta para hacer esto.');
    return {'Authorization': 'Bearer ${current.token}'};
  }

  Map<String, String> get _jsonAuth => {'Content-Type': 'application/json', ..._auth};

  Future<void> _keep(String email, String token) async {
    final me = await _limite(
      _http.get(Uri.parse('$apiBase/api/v1/auth/me'), headers: {'Authorization': 'Bearer $token'}),
    );
    _expect(me);
    await _store(email, token, jsonDecode(me.body) as Map<String, dynamic>);
    sesionCaducada = false;
    _touched();
  }

  /// Guarda la sesión. Con [expected], solo si sigue siendo la misma: si se
  /// cerró mientras tanto, no se resucita el token en disco.
  Future<void> _store(String email, String token, Map<String, dynamic> me, {Account? expected}) async {
    if (expected != null && account != expected) return;
    final next = Account(
      token: token,
      id: me['id'] as String? ?? '',
      displayName: me['display_name'] as String,
      role: me['role'] as String,
      email: email,
    );
    account = next;
    final prefs = await SharedPreferences.getInstance();
    final values = {
      'token': token,
      'user_id': next.id,
      'display_name': next.displayName,
      'role': next.role,
      'email': email,
    };
    for (final entry in values.entries) {
      if (account != next) return;
      await prefs.setString(entry.key, entry.value);
    }
  }

  void _expect(http.Response response) {
    if (response.statusCode == 401 && account != null) {
      sesionCaducada = true;
      unawaited(logout());
      throw ApiException('La sesión ha caducado. Vuelve a entrar.');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw ApiException(_detail(response), status: response.statusCode);
  }

  String _detail(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      final detail = body['detail'];
      if (detail is String) return detail;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] is String) return first['msg'] as String;
      }
    } catch (_) {}
    return 'La API respondió ${response.statusCode}';
  }
}

/// Da acceso a la API desde cualquier página, también las que se abren encima.
class ApiScope extends InheritedWidget {
  const ApiScope({super.key, required this.api, required super.child});

  final VocesApi api;

  static VocesApi of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ApiScope>()!.api;

  static VocesApi? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ApiScope>()?.api;

  @override
  bool updateShouldNotify(ApiScope old) => old.api != api;
}
