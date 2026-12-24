import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/placa.dart';

/// Buscador de pueblos, barrios y calles: busca mientras se escribe (desde
/// tres letras) y enseña los lugares encontrados debajo. Con [onHistoria]
/// busca además historias (desde dos letras) y las enseña aparte.
class BuscadorLugares extends StatefulWidget {
  const BuscadorLugares({super.key, required this.api, required this.onLugar, this.onHistoria, this.alFinal});

  final VocesApi api;
  final ValueChanged<PlaceHit> onLugar;
  final ValueChanged<StoryPin>? onHistoria;

  /// Lo que va dentro de la píldora, a la derecha.
  final Widget? alFinal;

  @override
  State<BuscadorLugares> createState() => _BuscadorLugaresState();
}

class _BuscadorLugaresState extends State<BuscadorLugares> {
  final _texto = TextEditingController();
  final _foco = FocusNode();
  Timer? _espera;
  Timer? _esperaHistorias;
  List<PlaceHit> _lugares = [];
  List<StoryPin> _historias = [];
  bool _buscando = false;
  bool _buscandoHistorias = false;
  bool _falloHistorias = false;
  bool _abierta = false;
  String? _aviso;
  int _ticket = 0;

  @override
  void initState() {
    super.initState();
    _foco.addListener(_alEnfocar);
  }

  @override
  void dispose() {
    _espera?.cancel();
    _esperaHistorias?.cancel();
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _alEnfocar() => setState(() {});

  void _cambio(String valor) {
    _espera?.cancel();
    final consulta = valor.trim();
    final ticket = ++_ticket;
    if (widget.onHistoria != null) _cambioHistorias(consulta, ticket);
    if (consulta.length < 3) {
      setState(() {
        _lugares = [];
        _buscando = false;
        _aviso = null;
      });
      return;
    }
    setState(() {
      _buscando = true;
      _aviso = null;
    });
    _espera = Timer(const Duration(milliseconds: 450), () async {
      List<PlaceHit> encontrados;
      String? aviso;
      try {
        encontrados = await widget.api.searchPlaces(consulta);
        if (encontrados.isEmpty) aviso = 'No encontramos ese sitio. Prueba con el nombre del pueblo.';
      } catch (_) {
        encontrados = [];
        aviso = 'No se pudo buscar. Revisa la conexión.';
      }
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _lugares = encontrados;
        _buscando = false;
        _aviso = aviso;
      });
    });
  }

  void _cambioHistorias(String consulta, int ticket) {
    _esperaHistorias?.cancel();
    final buscar = consulta.length >= 2;
    setState(() {
      _lugares = [];
      _historias = [];
      _abierta = buscar;
      _buscandoHistorias = buscar;
      _falloHistorias = false;
    });
    if (!buscar) return;
    _esperaHistorias = Timer(const Duration(milliseconds: 250), () async {
      var encontradas = <StoryPin>[];
      var fallo = false;
      try {
        encontradas = await widget.api.searchStories(consulta);
      } catch (_) {
        fallo = true;
      }
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _historias = encontradas.take(5).toList();
        _buscandoHistorias = false;
        _falloHistorias = fallo;
      });
    });
  }

  void _borrar() {
    _texto.clear();
    _cambio('');
    _foco.requestFocus();
  }

  void _elegir(PlaceHit lugar) {
    _cerrar(lugar.name);
    widget.onLugar(lugar);
  }

  void _elegirHistoria(StoryPin historia) {
    _cerrar(historia.title);
    widget.onHistoria!(historia);
  }

  void _cerrar(String texto) {
    _ticket++;
    _espera?.cancel();
    _esperaHistorias?.cancel();
    _texto.text = texto;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _lugares = [];
      _historias = [];
      _buscando = false;
      _buscandoHistorias = false;
      _falloHistorias = false;
      _abierta = false;
      _aviso = null;
    });
  }

  Widget _fila({
    required bool primera,
    required bool destacada,
    required VoidCallback onPressed,
    required Widget child,
  }) {
    final c = VdlColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: destacada ? c.acentoVelo : null,
        border: primera ? null : Border(top: BorderSide(color: c.filete, width: 1.5)),
      ),
      child: PlacaPulsable(
        onPressed: onPressed,
        hunde: false,
        radio: 0,
        minimo: const Size(48, 60),
        alineacion: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: child,
      ),
    );
  }

  Widget _cabecera(String texto) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        texto,
        style: Theme.of(context).textTheme.bodySmall!
            .copyWith(fontWeight: FontWeight.w800, color: VdlColors.of(context).piedra),
      ),
    ),
  );

  Widget _filaHistoria(int i, StoryPin historia) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final apoyo = letra.bodySmall!.copyWith(color: c.piedra);
    return _fila(
      primera: i == 0,
      destacada: i == 0 && !_buscando && _lugares.isEmpty,
      onPressed: () => _elegirHistoria(historia),
      child: Row(
        children: [
          Icon(
            TipoVisual.de(historia.category).icono,
            size: 22,
            color: TipoVisual.de(historia.category).texto(Theme.of(context).brightness),
            semanticLabel: categoryLabel(historia.category),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(historia.title, style: letra.bodyMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w800)),
                Text(historia.placeName, style: apoyo),
                Text(
                  [
                    ?decadeLabel(historia.decade),
                    contadaPor(historia.narratorName, historia.narratorRelation, deceased: historia.narratorDeceased),
                  ].join(' · '),
                  style: apoyo,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final estilo = letra.bodyMedium!.copyWith(fontSize: 18);
    final hayTexto = _texto.text.isNotEmpty;
    final campo = Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: EdgeInsets.only(left: 18, right: hayTexto || widget.alFinal != null ? 6 : 12),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(29),
        boxShadow: [sombraPlaca(c)],
      ),
      // Por delante, para que el anillo no mueva lo de dentro al aparecer.
      // Siempre presente: quitarla rehace el campo y se pierde el foco.
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: _foco.hasFocus ? c.acento : Colors.transparent, width: 2.5),
        borderRadius: BorderRadius.circular(29),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 22, color: c.piedra),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              label: widget.onHistoria == null ? 'Buscar un pueblo, barrio o calle' : 'Buscar un sitio o una historia',
              textField: true,
              child: TextField(
                controller: _texto,
                focusNode: _foco,
                onChanged: _cambio,
                onSubmitted: (_) {
                  if (_lugares.isNotEmpty) {
                    _elegir(_lugares.first);
                  } else if (!_buscando && _historias.isNotEmpty) {
                    _elegirHistoria(_historias.first);
                  }
                },
                textInputAction: TextInputAction.search,
                cursorColor: c.acentoHondo,
                style: estilo,
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  // La etiqueta ya la pone el Semantics de arriba: la pista solo se ve.
                  hint: ExcludeSemantics(
                    child: Text(
                      widget.onHistoria == null ? 'Busca un pueblo, barrio o calle' : 'Busca un sitio o una historia',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: estilo.copyWith(color: c.piedra),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (hayTexto)
            Tooltip(
              message: 'Borrar la búsqueda',
              excludeFromSemantics: true,
              child: PlacaPulsable(
                onPressed: _borrar,
                etiqueta: 'Borrar la búsqueda',
                radio: 24,
                child: Icon(LucideIcons.x, size: 22, color: c.piedra),
              ),
            ),
          ?widget.alFinal,
        ],
      ),
    );
    final conHistorias = widget.onHistoria != null;
    final String? mensaje;
    if (!conHistorias) {
      mensaje = _buscando ? 'Buscando lugares…' : _aviso;
    } else if (_historias.isNotEmpty || _lugares.isNotEmpty) {
      mensaje = null;
    } else if (_buscando || _buscandoHistorias) {
      mensaje = 'Buscando…';
    } else {
      // Un aviso de sitios con la lista vacía puede ser «no hay» o un fallo.
      final fallo = _falloHistorias || (_aviso?.startsWith('No se pudo') ?? false);
      mensaje = fallo ? 'No se pudo buscar. Revisa la conexión.' : 'No encontramos nada con eso.';
    }
    // Al elegir se rellena el campo: la caja no debe volver a salir.
    final hayCaja = _lugares.isNotEmpty || _historias.isNotEmpty || (mensaje != null && (!conHistorias || _abierta));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Siempre dentro de la columna: si el campo cambiara de sitio al salir la
        // caja, se reharía y el teclado se cerraría a media palabra.
        campo,
        if (hayCaja) const SizedBox(height: 8),
        if (hayCaja)
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
              decoration: BoxDecoration(
                color: c.superficie,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [sombraPlaca(c, 4)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Semantics(
                  container: true,
                  label: conHistorias ? 'Resultados de la búsqueda' : 'Lugares encontrados',
                  child: SingleChildScrollView(
                    child: mensaje != null
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                mensaje,
                                style: letra.bodyMedium!.copyWith(fontWeight: FontWeight.w700, color: c.piedra),
                              ),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_historias.isNotEmpty) _cabecera('Historias'),
                              for (final (i, historia) in _historias.indexed) _filaHistoria(i, historia),
                              if (conHistorias && (_lugares.isNotEmpty || _buscando)) _cabecera('Sitios'),
                              if (conHistorias && _buscando)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                  child: Text('Buscando lugares…', style: letra.bodySmall!.copyWith(color: c.piedra)),
                                ),
                              for (final (i, lugar) in _lugares.indexed)
                                _fila(
                                  primera: i == 0,
                                  destacada: i == 0,
                                  onPressed: () => _elegir(lugar),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lugar.name,
                                        style: letra.bodyMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
                                      ),
                                      if (lugar.context.isNotEmpty || lugar.kindLabel.isNotEmpty)
                                        Text(
                                          [
                                            if (lugar.kindLabel.isNotEmpty) lugar.kindLabel,
                                            if (lugar.context.isNotEmpty) lugar.context,
                                          ].join(' · '),
                                          style: letra.bodySmall!.copyWith(color: c.piedra),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
