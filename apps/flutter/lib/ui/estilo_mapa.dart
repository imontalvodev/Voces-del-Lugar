import 'dart:convert';

import 'package:flutter/material.dart';

/// El dibujo del mapa: calles, agua, parques y edificios con los colores de la
/// app, en claro y en oscuro. Las teselas son vectoriales, de OpenFreeMap.
String estiloMapa(Brightness brillo) => brillo == Brightness.dark ? _oscuro : _claro;

final _claro = _estilo(
  fondo: '#CFE6B8',
  ciudad: '#F2E8D2',
  verde: '#A9D48C',
  agua: '#7CC6EA',
  edificio: '#F7D9B8',
  bordeEdificio: '#DDB58B',
  calle: '#FFFFFF',
  bordeCalle: '#C9B294',
  avenida: '#FFF3C9',
  bordeAvenida: '#D9BF7A',
  tren: '#A08B70',
  limite: '#8A9A78',
  texto: '#41532F',
  textoFuerte: '#1E2B52',
  textoAgua: '#14506E',
  halo: '#FFFFFF',
);

final _oscuro = _estilo(
  fondo: '#1A2B33',
  ciudad: '#222A47',
  verde: '#23423A',
  agua: '#123F63',
  edificio: '#2D3558',
  bordeEdificio: '#414B78',
  calle: '#4C5784',
  bordeCalle: '#121830',
  avenida: '#7A683A',
  bordeAvenida: '#121830',
  tren: '#5D689A',
  limite: '#7682AE',
  texto: '#C6CFEA',
  textoFuerte: '#F0F3FC',
  textoAgua: '#93CDEF',
  halo: '#121830',
);

const _nombre = [
  'coalesce',
  ['get', 'name:es'],
  ['get', 'name:latin'],
  ['get', 'name'],
];

/// Grosor en píxeles que crece con el zoom.
List<Object> _ancho(List<num> pasos) => [
  'interpolate',
  ['exponential', 1.5],
  ['zoom'],
  ...pasos,
];

Object _clase(List<String> clases) => [
  'match',
  ['get', 'class'],
  clases,
  true,
  false,
];

String _estilo({
  required String fondo,
  required String ciudad,
  required String verde,
  required String agua,
  required String edificio,
  required String bordeEdificio,
  required String calle,
  required String bordeCalle,
  required String avenida,
  required String bordeAvenida,
  required String tren,
  required String limite,
  required String texto,
  required String textoFuerte,
  required String textoAgua,
  required String halo,
}) {
  Map<String, Object> capa(
    String id,
    String tipo,
    String origen, {
    Object? filtro,
    num? desde,
    Map<String, Object> pintura = const {},
    Map<String, Object> forma = const {},
  }) => {
    'id': id,
    'type': tipo,
    'source': 'mapa',
    'source-layer': origen,
    'filter': ?filtro,
    'minzoom': ?desde,
    'paint': pintura,
    'layout': forma,
  };

  const redonda = {'line-cap': 'round', 'line-join': 'round'};
  const menores = ['minor', 'service'];
  const medias = ['secondary', 'tertiary'];
  const grandes = ['motorway', 'trunk', 'primary'];
  final sendas = _clase(['path', 'track']);

  // Cada vía son dos trazos: el borde, debajo, y la calzada.
  List<Map<String, Object>> via(
    String id,
    List<String> clases,
    num desde,
    List<num> pasos,
    String color,
    String borde,
  ) {
    final ancho = _ancho(pasos);
    return [
      capa(
        '$id-borde',
        'line',
        'transportation',
        filtro: _clase(clases),
        desde: desde,
        forma: redonda,
        pintura: {
          'line-color': borde,
          'line-width': _ancho([for (final (i, p) in pasos.indexed) i.isOdd ? p + 2 : p]),
        },
      ),
      capa(
        id,
        'line',
        'transportation',
        filtro: _clase(clases),
        desde: desde,
        forma: redonda,
        pintura: {'line-color': color, 'line-width': ancho},
      ),
    ];
  }

  final chicas = via('calles', menores, 13, [13, 1, 15, 5, 16, 9, 18, 26, 20, 80], calle, bordeCalle);
  final normales = via('calles-medias', medias, 9, [9, .5, 12, 2, 15, 9, 16, 14, 18, 36, 20, 110], calle, bordeCalle);
  final mayores = via(
    'avenidas',
    grandes,
    7,
    [7, .3, 9, 1, 12, 4, 15, 12, 16, 18, 18, 44, 20, 130],
    avenida,
    bordeAvenida,
  );

  Map<String, Object> rotulo(String fuente, Object tamano, {num relleno = 2}) => {
    'text-field': _nombre,
    'text-font': [fuente],
    'text-size': tamano,
    'text-padding': relleno,
  };
  Map<String, Object> tinta(String color) => {'text-color': color, 'text-halo-color': halo, 'text-halo-width': 1.6};

  return jsonEncode({
    'version': 8,
    'name': 'Voces del Lugar',
    'glyphs': 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
    'sources': {
      'mapa': {'type': 'vector', 'url': 'https://tiles.openfreemap.org/planet'},
    },
    'layers': [
      {
        'id': 'fondo',
        'type': 'background',
        'paint': {'background-color': fondo},
      },
      capa(
        'ciudad',
        'fill',
        'landuse',
        filtro: _clase(['residential', 'suburb', 'quarter', 'neighbourhood', 'commercial', 'retail', 'industrial']),
        pintura: {'fill-color': ciudad},
      ),
      capa(
        'bosque',
        'fill',
        'landcover',
        filtro: _clase(['wood', 'grass']),
        pintura: {'fill-color': verde, 'fill-opacity': .6},
      ),
      capa('verde', 'fill', 'park', pintura: {'fill-color': verde, 'fill-opacity': .35}),
      capa(
        'parques',
        'fill',
        'landcover',
        filtro: [
          'match',
          ['get', 'subclass'],
          ['park', 'garden', 'village_green', 'recreation_ground'],
          true,
          false,
        ],
        desde: 11,
        pintura: {'fill-color': verde},
      ),
      capa(
        'cementerios',
        'fill',
        'landuse',
        filtro: _clase(['cemetery', 'pitch', 'playground']),
        desde: 13,
        pintura: {'fill-color': verde, 'fill-opacity': .7},
      ),
      capa('agua', 'fill', 'water', pintura: {'fill-color': agua}),
      capa(
        'rios',
        'line',
        'waterway',
        desde: 8,
        forma: redonda,
        pintura: {
          'line-color': agua,
          'line-width': _ancho([8, .6, 13, 2, 17, 8]),
        },
      ),
      capa(
        'plazas',
        'fill',
        'transportation',
        filtro: [
          'match',
          ['geometry-type'],
          ['Polygon', 'MultiPolygon'],
          true,
          false,
        ],
        desde: 14,
        pintura: {'fill-color': calle},
      ),
      capa(
        'sendas',
        'line',
        'transportation',
        filtro: sendas,
        desde: 14,
        forma: redonda,
        pintura: {
          'line-color': calle,
          'line-width': _ancho([14, .8, 17, 3, 20, 14]),
        },
      ),
      // Todos los bordes antes que las calzadas: así los cruces quedan abiertos.
      chicas.first,
      normales.first,
      mayores.first,
      chicas.last,
      normales.last,
      mayores.last,
      capa(
        'tren',
        'line',
        'transportation',
        filtro: _clase(['rail', 'transit']),
        desde: 11,
        pintura: {
          'line-color': tren,
          'line-width': _ancho([11, .8, 16, 2]),
        },
      ),
      capa(
        'edificios',
        'fill',
        'building',
        desde: 14,
        pintura: {'fill-color': edificio, 'fill-outline-color': bordeEdificio},
      ),
      capa(
        'limites',
        'line',
        'boundary',
        filtro: [
          '<=',
          ['get', 'admin_level'],
          4,
        ],
        pintura: {
          'line-color': limite,
          'line-width': 1,
          'line-dasharray': [3, 2],
        },
      ),
      capa(
        'nombre-agua',
        'symbol',
        'water_name',
        forma: {
          ...rotulo('Noto Sans Italic', 13),
          'symbol-placement': [
            'match',
            ['geometry-type'],
            ['LineString', 'MultiLineString'],
            'line',
            'point',
          ],
        },
        pintura: tinta(textoAgua),
      ),
      capa(
        'nombre-calle',
        'symbol',
        'transportation_name',
        desde: 14,
        forma: {
          ...rotulo('Noto Sans Regular', _ancho([14, 12, 18, 16])),
          'symbol-placement': 'line',
          'symbol-spacing': 320,
        },
        pintura: tinta(texto),
      ),
      capa(
        'nombre-barrio',
        'symbol',
        'place',
        filtro: _clase(['suburb', 'quarter', 'neighbourhood', 'hamlet', 'isolated_dwelling']),
        desde: 12,
        forma: rotulo('Noto Sans Bold', 14, relleno: 8),
        pintura: tinta(texto),
      ),
      capa(
        'nombre-pueblo',
        'symbol',
        'place',
        filtro: _clase(['village', 'town']),
        desde: 8,
        forma: rotulo('Noto Sans Bold', _ancho([8, 12, 14, 18]), relleno: 6),
        pintura: tinta(textoFuerte),
      ),
      capa(
        'nombre-ciudad',
        'symbol',
        'place',
        filtro: _clase(['city', 'state', 'country']),
        forma: {
          ...rotulo('Noto Sans Bold', _ancho([4, 13, 12, 22]), relleno: 6),
          'symbol-sort-key': [
            'coalesce',
            ['get', 'rank'],
            99,
          ],
        },
        pintura: tinta(textoFuerte),
      ),
    ],
  });
}
