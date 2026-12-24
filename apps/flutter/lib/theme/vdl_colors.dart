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
  // añil, ocre y carmín, la sombra sólida de las fichas y el velo de los diálogos.
  final Color sobreAcento, sobreOcre, sobrePeligro, sombra, scrim;

  static VdlColors of(BuildContext context) => Theme.of(context).extension<VdlColors>()!;

  static const claro = VdlColors(
    fondo: Color(0xFFF1F4F7),
    superficie: Color(0xFFFFFFFF),
    ficha: Color(0xFFF7F9FB),
    tinta: Color(0xFF17212B),
    piedra: Color(0xFF51606E),
    filete: Color(0xFFD3DAE1),
    borde: Color(0xFF7B8894),
    acento: Color(0xFFB3204D),
    acentoHondo: Color(0xFF8A1439),
    acentoVelo: Color(0xFFFBE9EF),
    ocre: Color(0xFFF2B632),
    ocreTinta: Color(0xFF8A5A00),
    peligro: Color(0xFFA33A00),
    verde: Color(0xFF2F6B4F),
    sombraBoton: Color(0x4717212B),
    sobreAcento: Color(0xFFFFFFFF),
    sobreOcre: Color(0xFF17212B),
    sobrePeligro: Color(0xFFFFFFFF),
    sombra: Color(0x2917212B),
    scrim: Color(0x9E17212B),
  );
  static const oscuro = VdlColors(
    fondo: Color(0xFF11171D),
    superficie: Color(0xFF263240),
    ficha: Color(0xFF2E3B4A),
    tinta: Color(0xFFF1F4F7),
    piedra: Color(0xFFB7C1CB),
    filete: Color(0xFF40505F),
    borde: Color(0xFF93A1AF),
    acento: Color(0xFFFF8FB0),
    acentoHondo: Color(0xFFFFC2D4),
    acentoVelo: Color(0xFF3B1F2B),
    ocre: Color(0xFFF2C14E),
    ocreTinta: Color(0xFFF2C14E),
    peligro: Color(0xFFFFB08A),
    verde: Color(0xFF7CC4A0),
    sombraBoton: Color(0x80000000),
    sobreAcento: Color(0xFF2A0714),
    sobreOcre: Color(0xFF11171D),
    sobrePeligro: Color(0xFF2B1000),
    sombra: Color(0x66000000),
    scrim: Color(0xB3000000),
  );

  @override
  VdlColors copyWith() => this;
  @override
  VdlColors lerp(VdlColors? other, double t) => t < .5 ? this : (other ?? this);
}
