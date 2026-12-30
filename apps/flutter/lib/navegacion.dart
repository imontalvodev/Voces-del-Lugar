import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Las secciones de la app. El mapa es la portada y las demás se abren encima.
/// «Revisar» solo existe para quien modera.
enum Seccion {
  mapa('/', 'Mapa', LucideIcons.map),
  contar('/contar/sitio', 'Contar', LucideIcons.mic),
  cuenta('/cuenta', 'Cuenta', LucideIcons.user),
  revisar('/revisar', 'Por revisar', LucideIcons.inbox);

  const Seccion(this.ruta, this.nombre, this.icono);

  final String ruta;
  final String nombre;
  final IconData icono;
}

/// La sección a la que lleva una dirección escrita o pegada.
Seccion seccionDeRuta(String? ruta) {
  final camino = Uri.tryParse(ruta ?? '/')?.path ?? '/';
  if (camino.startsWith('/contar')) return Seccion.contar;
  if (camino == '/cuenta' || camino == '/entrar' || camino == '/crear-cuenta') return Seccion.cuenta;
  if (camino.startsWith('/revisar')) return Seccion.revisar;
  return Seccion.mapa;
}

/// El armazón de la app: enseña una sección a pantalla completa y mantiene
/// vivas las que ya se han abierto; las demás no se construyen, porque cada
/// mapa arranca su propio motor. Sin margen superior propio: el mapa pinta bajo
/// la barra de estado y cada una de las otras pantallas pone el suyo.
class Armazon extends StatefulWidget {
  const Armazon({super.key, required this.seccion, required this.paginas, this.moderador = false});

  final Seccion seccion;
  final Map<Seccion, Widget> paginas;
  final bool moderador;

  @override
  State<Armazon> createState() => _ArmazonState();
}

class _ArmazonState extends State<Armazon> {
  final _abiertas = <Seccion>{};

  @override
  Widget build(BuildContext context) {
    final orden = [Seccion.mapa, Seccion.contar, Seccion.cuenta, if (widget.moderador) Seccion.revisar];
    final actual = orden.contains(widget.seccion) ? widget.seccion : Seccion.mapa;
    _abiertas.add(actual);
    return Scaffold(
      body: IndexedStack(
        sizing: StackFit.expand,
        index: orden.indexOf(actual),
        children: [
          for (final s in orden)
            TickerMode(
              key: ValueKey(s),
              enabled: s == actual,
              child: _abiertas.contains(s) ? widget.paginas[s]! : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

/// Cada sección guarda su propia pila: al volver a ella, sigues donde lo
/// dejaste. Avisa cuando la pila cambia para recalcular el botón Atrás.
class PilaSeccion extends StatefulWidget {
  const PilaSeccion({super.key, required this.navigatorKey, required this.raiz, this.onCambio});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget raiz;
  final VoidCallback? onCambio;

  @override
  State<PilaSeccion> createState() => _PilaSeccionState();
}

class _PilaSeccionState extends State<PilaSeccion> {
  late final _observador = _Observador(() => widget.onCambio?.call());

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: widget.navigatorKey,
      observers: [_observador],
      onGenerateRoute: (settings) => MaterialPageRoute<void>(settings: settings, builder: (_) => widget.raiz),
    );
  }
}

class _Observador extends NavigatorObserver {
  _Observador(this.cambio);

  final VoidCallback cambio;

  void _avisar() => WidgetsBinding.instance.addPostFrameCallback((_) => cambio());

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _avisar();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _avisar();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _avisar();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _avisar();
}

/// Una petición de ir a una sección (y, en el mapa, a un lugar) desde una
/// pantalla que no cuelga de la shell, como «Esta historia no está».
typedef Rumbo = ({Seccion seccion, String? lugarId, LatLng? punto});

final rumbo = ValueNotifier<Rumbo?>(null);

void irA(Seccion seccion, {String? lugarId, LatLng? punto}) {
  rumbo.value = (seccion: seccion, lugarId: lugarId, punto: punto);
}
