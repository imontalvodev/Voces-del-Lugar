import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:voces/theme/vdl_colors.dart';

const radioZona = 800.0;

LatLng puntoDeZona(LatLng p) => LatLng((p.latitude * 100).round() / 100, (p.longitude * 100).round() / 100);

CircleLayer capaZonas(BuildContext context, Iterable<LatLng> puntos) {
  final c = VdlColors.of(context);
  return CircleLayer(
    circles: [
      for (final punto in puntos)
        CircleMarker(
          point: punto,
          radius: radioZona,
          useRadiusInMeter: true,
          color: c.acentoVelo.withValues(alpha: .5),
          borderColor: c.acento,
          borderStrokeWidth: 2,
        ),
    ],
  );
}
