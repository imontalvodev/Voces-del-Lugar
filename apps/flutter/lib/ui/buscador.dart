import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/api.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/placa.dart';

/// Buscador de pueblos, barrios y calles: busca mientras se escribe (desde
/// tres letras) y enseña los lugares encontrados debajo.
class BuscadorLugares extends StatefulWidget {
  const BuscadorLugares({super.key, required this.api, required this.onLugar, this.alFinal});

  final VocesApi api;
  final ValueChanged<PlaceHit> onLugar;

  /// Lo que va dentro de la píldora, a la derecha.
  final Widget? alFinal;

  @override
  State<BuscadorLugares> createState() => _BuscadorLugaresState();
}

class _BuscadorLugaresState extends State<BuscadorLugares> {
  final _texto = TextEditingController();
  final _foco = FocusNode();
  Timer? _espera;
  List<PlaceHit> _lugares = [];
  bool _buscando = false;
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
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _alEnfocar() => setState(() {});

  void _cambio(String valor) {
    _espera?.cancel();
    final consulta = valor.trim();
    final ticket = ++_ticket;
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

  void _borrar() {
    _texto.clear();
    _cambio('');
    _foco.requestFocus();
  }

  void _elegir(PlaceHit lugar) {
    _ticket++;
    _texto.text = lugar.name;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _lugares = [];
      _buscando = false;
      _aviso = null;
    });
    widget.onLugar(lugar);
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
              label: 'Buscar un pueblo, barrio o calle',
              textField: true,
              child: TextField(
                controller: _texto,
                focusNode: _foco,
                onChanged: _cambio,
                onSubmitted: (_) {
                  if (_lugares.isNotEmpty) _elegir(_lugares.first);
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
                      'Busca un pueblo, barrio o calle',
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
    final hayCaja = _buscando || _lugares.isNotEmpty || _aviso != null;
    final mensaje = _buscando ? 'Buscando lugares…' : _aviso;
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
                  label: 'Lugares encontrados',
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
                              for (final (i, lugar) in _lugares.indexed)
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: i == 0 ? c.acentoVelo : null,
                                    border: i == 0 ? null : Border(top: BorderSide(color: c.filete, width: 1.5)),
                                  ),
                                  child: PlacaPulsable(
                                    onPressed: () => _elegir(lugar),
                                    hunde: false,
                                    radio: 0,
                                    minimo: const Size(48, 60),
                                    alineacion: Alignment.centerLeft,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
