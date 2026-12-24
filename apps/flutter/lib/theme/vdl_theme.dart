// lib/theme/vdl_theme.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:voces/theme/vdl_colors.dart';

ThemeData vdlTheme(VdlColors c, Brightness b) {
  const ui = 'AtkinsonHyperlegibleNext';
  final text = TextTheme(
    displaySmall: TextStyle(fontFamily: ui, fontSize: 44, height: 1.12, fontWeight: FontWeight.w800), // display
    headlineMedium: TextStyle(
      fontFamily: ui,
      fontSize: 34,
      height: 1.12,
      fontWeight: FontWeight.w800,
    ), // titulo (28 en compacto)
    titleLarge: TextStyle(fontFamily: ui, fontSize: 23, height: 1.2, fontWeight: FontWeight.w800), // seccion
    titleMedium: TextStyle(fontFamily: ui, fontSize: 21, height: 1.2, fontWeight: FontWeight.w800), // tarjeta
    bodyLarge: TextStyle(fontFamily: ui, fontSize: 19, height: 1.65), // lectura
    bodyMedium: TextStyle(fontFamily: ui, fontSize: 18, height: 1.5), // cuerpo
    bodySmall: TextStyle(fontFamily: ui, fontSize: 16, height: 1.5), // apoyo (mínimo)
    labelLarge: TextStyle(fontFamily: ui, fontSize: 18, fontWeight: FontWeight.w800), // botón grande
  ).apply(bodyColor: c.tinta, displayColor: c.tinta);

  final borde = BorderSide(color: c.borde, width: 1.5);
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    scaffoldBackgroundColor: c.fondo,
    colorScheme: ColorScheme(
      brightness: b,
      primary: c.acento,
      onPrimary: c.sobreAcento,
      secondary: c.ocre,
      onSecondary: c.sobreOcre,
      error: c.peligro,
      onError: c.sobrePeligro,
      surface: c.superficie,
      onSurface: c.tinta,
      surfaceContainerHighest: c.ficha,
      outline: c.borde,
      outlineVariant: c.filete,
    ),
    textTheme: text,
    extensions: [c],
    splashFactory: NoSplash.splashFactory, // al pulsar se hunde, sin onda
    materialTapTargetSize: MaterialTapTargetSize.padded,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 56),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: text.labelLarge,
        backgroundColor: c.acento,
        disabledBackgroundColor: c.filete,
        disabledForegroundColor: c.piedra,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 56),
        foregroundColor: c.acento,
        backgroundColor: c.superficie,
        side: BorderSide(color: c.acento, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.superficie,
      contentPadding: const EdgeInsets.all(14),
      enabledBorder: OutlineInputBorder(borderSide: borde, borderRadius: BorderRadius.circular(14)),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: c.acentoHondo, width: 3),
        borderRadius: BorderRadius.circular(14),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: c.peligro, width: 2),
        borderRadius: BorderRadius.circular(14),
      ),
      errorStyle: TextStyle(color: c.peligro, fontWeight: FontWeight.w700, fontSize: 16),
      helperMaxLines: 3,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: c.superficie,
      indicatorColor: c.acentoVelo,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.superficie,
      barrierColor: c.scrim,
      shape: RoundedRectangleBorder(side: borde, borderRadius: BorderRadius.circular(16)),
    ),
  );
}

// Sombra suave de lo que flota sobre el mapa
BoxShadow sombraPlaca(VdlColors c, [double d = 2]) =>
    BoxShadow(color: c.sombraBoton, offset: Offset(0, d), blurRadius: d * 4);

// Datos cortos: tiempos, estados, recuentos
const registro = TextStyle(
  fontFamily: 'AtkinsonHyperlegibleNext',
  fontSize: 17,
  height: 1.45,
  fontWeight: FontWeight.w700,
);

/// Las barras del móvil, sin franjas: el mapa llega hasta arriba y la de abajo
/// sigue el color de las hojas.
SystemUiOverlayStyle barrasDelSistema(BuildContext context) {
  final oscuro = Theme.of(context).brightness == Brightness.dark;
  final iconos = oscuro ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: iconos,
    statusBarBrightness: Theme.of(context).brightness,
    systemNavigationBarColor: VdlColors.of(context).superficie,
    systemNavigationBarIconBrightness: iconos,
  );
}
