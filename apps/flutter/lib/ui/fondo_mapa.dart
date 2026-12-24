import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show CameraConstraint;
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:maplibre/maplibre.dart' show MapStyle;
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/estilo_mapa.dart';

/// MapLibre no admite salirse del mundo por arriba ni por abajo.
final limiteMundo = CameraConstraint.containLatitude();

/// El dibujo del mapa con los colores del tema activo. Va dentro de un
/// `FlutterMap`, debajo de las chinchetas.
class FondoMapa extends StatelessWidget {
  const FondoMapa({super.key});

  @override
  Widget build(BuildContext context) {
    final brillo = Theme.of(context).brightness;
    return MapLibreLayer(
      key: ValueKey(brillo),
      style: MapStyle.json(estiloMapa(brillo)),
      // El mapa de una sección que no se ve no gasta batería.
      paused: !TickerMode.valuesOf(context).enabled,
    );
  }
}

/// De quién son los datos del mapa: su licencia obliga a decirlo siempre.
class AtribucionMapa extends StatelessWidget {
  const AtribucionMapa({super.key});

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: c.superficie.withValues(alpha: .88),
      child: Text(
        '© OpenMapTiles © OpenStreetMap',
        // Es obligatorio, pero con la letra muy grande taparía medio mapa.
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        style: TextStyle(fontFamily: 'Gabarito', fontSize: 13, height: 1.3, color: c.piedra),
      ),
    );
  }
}
