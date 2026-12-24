// lib/theme/vdl_colors.dart
import 'package:flutter/material.dart';

@immutable
class VdlColors extends ThemeExtension<VdlColors> {
  const VdlColors({
    required this.fondo,
    required this.superficie,
    required this.ficha,
    required this.tinta,
    required this.piedra,
    required this.filete,
    required this.borde,
    required this.acento,
    required this.acentoHondo,
    required this.acentoVelo,
    required this.ocre,
    required this.ocreTinta,
    required this.peligro,
    required this.verde,
    required this.sombraBoton,
    required this.sobreAcento,
    required this.sobreOcre,
    required this.sobrePeligro,
    required this.sombra,
    required this.scrim,
    required this.pared,
    required this.mesa,
  });
  final Color fondo,
      superficie,
      ficha,
      tinta,
      piedra,
      filete,
      borde,
      acento,
      acentoHondo,
      acentoVelo,
      ocre,
      ocreTinta,
      peligro,
      verde,
      sombraBoton;

  // No están en el handoff pero sí en el CSS del diseño (.vdl): el texto sobre
  // azul, ocre y rojo, la sombra de las fichas y el velo de los diálogos.
  final Color sobreAcento, sobreOcre, sobrePeligro, sombra, scrim;

  /// Donde se apoya la cosa de cada historia al abrirla.
  final Color pared, mesa;

  static VdlColors of(BuildContext context) => Theme.of(context).extension<VdlColors>()!;

  static const claro = VdlColors(
    fondo: Color(0xFFF1F4FC),
    superficie: Color(0xFFFFFFFF),
    ficha: Color(0xFFEEF2FB),
    tinta: Color(0xFF1E2B52),
    piedra: Color(0xFF4D5979),
    filete: Color(0xFFD6DDEF),
    borde: Color(0xFF7480A3),
    acento: Color(0xFF2450D8),
    acentoHondo: Color(0xFF1B3FB0),
    acentoVelo: Color(0xFFE6ECFC),
    ocre: Color(0xFFF2B632),
    ocreTinta: Color(0xFF8A5A00),
    peligro: Color(0xFFA3231B),
    verde: Color(0xFF246B4A),
    sombraBoton: Color(0x4D1E2B52),
    sobreAcento: Color(0xFFFFFFFF),
    sobreOcre: Color(0xFF1E2B52),
    sobrePeligro: Color(0xFFFFFFFF),
    sombra: Color(0x291E2B52),
    scrim: Color(0x9E1E2B52),
    pared: Color(0xFFFFE0A8),
    mesa: Color(0xFFF3B65B),
  );
  static const oscuro = VdlColors(
    fondo: Color(0xFF121830),
    superficie: Color(0xFF1C2443),
    ficha: Color(0xFF263057),
    tinta: Color(0xFFF0F3FC),
    piedra: Color(0xFFB5C0DF),
    filete: Color(0xFF3A4674),
    borde: Color(0xFF8F9CC4),
    acento: Color(0xFFA9BEFF),
    acentoHondo: Color(0xFFD2DDFF),
    acentoVelo: Color(0xFF2A3768),
    ocre: Color(0xFFF2C14E),
    ocreTinta: Color(0xFFF2C14E),
    peligro: Color(0xFFFFB4A8),
    verde: Color(0xFF86D0AC),
    sombraBoton: Color(0x80000000),
    sobreAcento: Color(0xFF0E1A45),
    sobreOcre: Color(0xFF121830),
    sobrePeligro: Color(0xFF3A0A05),
    sombra: Color(0x66000000),
    scrim: Color(0xB3000000),
    pared: Color(0xFF31406F),
    mesa: Color(0xFF6B4A2A),
  );

  @override
  VdlColors copyWith() => this;
  @override
  VdlColors lerp(VdlColors? other, double t) => t < .5 ? this : (other ?? this);
}
