import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:voces/api.dart';
import 'package:voces/avisos_push.dart';
import 'package:voces/links.dart';
import 'package:voces/navegacion.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/theme/vdl_theme.dart';
import 'package:voces/ui/avisos.dart';
import 'package:voces/ui/campos.dart';
import 'package:voces/ui/chinchetas.dart';
import 'package:voces/ui/denunciar.dart';
import 'package:voces/ui/fondo_mapa.dart';
import 'package:voces/ui/galeria.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/pedir_avisos.dart';
import 'package:voces/ui/placa.dart';
import 'package:voces/ui/reproductor.dart';
import 'package:voces/ui/sello.dart';
import 'package:voces/ui/zona.dart';
import 'package:voces/theme/tipos.dart';

/// Una historia: el sitio en el mapa, quién la contaba, el reproductor, lo que
/// cuenta, la licencia en lenguaje llano y el enlace. Quien la subió la corrige
/// y quien modera la publica, la rechaza o la retira.
class StoryPage extends StatefulWidget {
  const StoryPage({super.key, required this.story, this.escuchar = false, this.conTeselas = true});

  final StoryPin story;

  /// Llega desde «Escuchar»: el audio empieza a sonar.
  final bool escuchar;
  final bool conTeselas;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  late StoryPin _story = widget.story;
  VocesApi? _api;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = ApiScope.maybeOf(context);
    if (api != null && _api == null) {
      _api = api;
      api.changes.addListener(_onChanged);
      _fetch();
    }
  }

  /// Si cambia la sesión (por ejemplo, caduca), las acciones se recalculan.
  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _api?.changes.removeListener(_onChanged);
    super.dispose();
  }

  /// La ficha pudo quedarse vieja: se trae como está ahora.
  Future<void> _fetch() async {
    try {
      final fresh = await _api!.story(widget.story.id);
      if (mounted) setState(() => _story = fresh);
    } catch (_) {
      // Se queda lo que ya se ve.
    }
  }

  /// Pide que avise de lo que se publique cerca: hace falta cuenta y avisos.
  Future<void> _vigilar() async {
    final api = _api;
    final avisos = AvisosPush.instancia;
    if (api == null || avisos == null) return;
    if (api.account == null) {
      mostrarNotificacion(context, 'Entra en tu cuenta para que te avisemos.', error: true);
      return;
    }
    if (!avisos.activos.value && !await pedirAvisos(context, avisos)) return;
    try {
      await api.watchPlace(_story.placeName, _story.point);
      if (mounted) {
        mostrarNotificacion(context, 'Te avisaremos de las historias nuevas a 2 km de ${_story.placeName}.');
      }
    } on ApiException catch (e) {
      if (mounted) mostrarNotificacion(context, e.message, error: true);
    } catch (_) {
      if (mounted) mostrarNotificacion(context, 'No hay conexión. Revisa el wifi o los datos.', error: true);
    }
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: enlacePublico(_story.id)));
    if (mounted) mostrarNotificacion(context, 'Enlace copiado. Ya puedes pegarlo donde quieras.');
  }

  Future<void> _compartir() async {
    final enlace = enlacePublico(_story.id);
    try {
      await SharePlus.instance.share(
        ShareParams(title: _story.title, subject: _story.title, text: '${_story.title}\n$enlace'),
      );
    } catch (_) {
      await _copiar();
    }
  }

  Future<void> _run(
    Future<StoryPin> Function(VocesApi api) action,
    String hecho, {
    String? deshacer,
    Future<StoryPin> Function(VocesApi api)? alDeshacer,
    String Function(StoryPin story)? segun,
  }) => _intentar((api) async {
    final updated = await action(api);
    if (!mounted) return;
    setState(() => _story = updated);
    HapticFeedback.mediumImpact();
    mostrarNotificacion(
      context,
      segun?.call(updated) ?? hecho,
      accion: deshacer,
      onAccion: alDeshacer == null ? null : () => _run(alDeshacer, 'Hecho. Vuelve a estar como antes.'),
    );
  });

  Future<void> _intentar(Future<void> Function(VocesApi api) action) async {
    final api = _api;
    if (api == null || _busy) return;
    setState(() => _busy = true);
    try {
      await action(api);
    } on ApiException catch (error) {
      if (mounted) mostrarNotificacion(context, error.message, error: true);
    } catch (_) {
      if (mounted) mostrarNotificacion(context, 'No hay conexión. Revisa el wifi o los datos.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _quitarFoto(Foto foto) => _intentar((api) async {
    await api.deletePhoto(foto.id);
    final fresh = await api.story(_story.id);
    if (mounted) setState(() => _story = fresh);
  });

  Future<void> _publicar() async {
    if (!await confirmarPublicar(context, _story)) return;
    await _run((api) => api.publish(_story.id), 'Publicada. Ya está en el mapa.');
  }

  Future<void> _rechazar() async {
    if (!await confirmReject(context, _story)) return;
    await _run((api) => api.reject(_story.id), 'Rechazada. No llegará al mapa.');
  }

  Future<void> _retirar() async {
    if (!await confirmarRetirar(context, _story)) return;
    final id = _story.id;
    await _run(
      (api) => api.unpublish(id),
      'Retirada. Ya no está en el mapa.',
      deshacer: 'Deshacer',
      alDeshacer: (api) => api.publish(id),
    );
  }

  Future<void> _retirarPropia() async {
    final si = await confirmar(
      context,
      titulo: '¿Retirar del mapa?',
      mensaje: '«${_story.title}» dejará de verse en el mapa. Podrás volver a publicarla.',
      si: 'Sí, retirar del mapa',
      peligro: true,
    );
    if (!si) return;
    await _run((api) => api.withdraw(_story.id), 'Retirada. Ya no está en el mapa.');
  }

  Future<void> _restaurar() => _run(
    (api) => api.restoreStory(_story.id),
    'Guardada. Saldrá en el mapa cuando pase la revisión.',
    segun: (story) =>
        story.published ? 'Vuelve a estar en el mapa.' : 'Guardada. Saldrá en el mapa cuando pase la revisión.',
  );

  Future<void> _borrar() async {
    final si = await confirmar(
      context,
      titulo: '¿Borrar la historia?',
      mensaje: 'Se borra para siempre, con su audio. No se puede deshacer.',
      si: 'Sí, borrar la historia',
      peligro: true,
    );
    if (!si || !mounted) return;
    await _intentar((api) async {
      await api.deleteStory(_story.id);
      if (!mounted) return;
      // El aviso va al ScaffoldMessenger de la app: sigue a la vista al volver.
      mostrarNotificacion(context, 'Historia borrada.');
      final navegador = Navigator.of(context);
      if (navegador.canPop()) {
        navegador.pop();
      } else {
        irA(Seccion.mapa);
      }
    });
  }

  Future<void> _denunciar() async {
    final denuncia = await pedirDenuncia(context);
    if (denuncia == null || !mounted) return;
    if (denuncia.motivo == 'family' && _api?.account == null) {
      final si = await confirmar(
        context,
        titulo: 'Antes de enviarlo',
        mensaje: 'Con una cuenta se retira al momento. Sin ella, queda anotado para revisarlo.',
        si: 'Enviar',
      );
      if (!si || !mounted) return;
    }
    await _intentar((api) async {
      await api.reportStory(_story.id, reason: denuncia.motivo, detail: denuncia.detalle);
      if (mounted) mostrarNotificacion(context, 'Gracias. Lo hemos anotado.');
    });
  }

  Future<void> _corregir() async {
    final patch = await editStory(context, _story);
    if (patch == null) return;
    String? changed(String value, String? before) => value == (before ?? '').trim() ? null : value;
    final title = changed(patch.title, _story.title);
    final body = changed(patch.body, _story.body);
    final narrator = changed(patch.narratorName, _story.narratorName);
    final relation = changed(patch.narratorRelation, _story.narratorRelation);
    if (title == null && body == null && narrator == null && relation == null) return;
    await _run(
      (api) => api.updateStory(_story.id, title: title, body: body, narratorName: narrator, narratorRelation: relation),
      'Corrección guardada.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final amplio = tamano(context) == Vdl.amplio;
    final esAutor = _api?.owns(_story) ?? false;
    final ficha = _Ficha(
      story: _story,
      esAutor: esAutor,
      busy: _busy,
      onRetirar: _retirarPropia,
      onRestaurar: _restaurar,
      onBorrar: esAutor || _api?.account?.role == 'admin' ? _borrar : null,
      onDenunciar: !esAutor && _story.published ? _denunciar : null,
      cabeceras: _api?.cabecerasMedios ?? const {},
      onQuitarFoto: esAutor || _api?.account?.role == 'admin' ? _quitarFoto : null,
      escuchar: widget.escuchar,
      onCopiar: _copiar,
      onVigilar: (AvisosPush.instancia?.disponible ?? false) ? _vigilar : null,
      onCorregir: (_api?.owns(_story) ?? false) && _story.pending && !_busy ? _corregir : null,
    );
    final moderacion = (_api?.account?.canModerate ?? false)
        ? _Moderacion(
            story: _story,
            busy: _busy,
            esAutor: esAutor,
            onPublicar: _publicar,
            onRechazar: _rechazar,
            onRetirar: _retirar,
          )
        : null;
    final compartir = kIsWeb ? _copiar : _compartir;
    final iconoVolver = Theme.of(context).platform == TargetPlatform.iOS
        ? LucideIcons.chevronLeft
        : LucideIcons.arrowLeft;
    final iconoCompartir = Theme.of(context).platform == TargetPlatform.iOS ? LucideIcons.share : LucideIcons.share2;

    if (amplio) {
      return Scaffold(
        backgroundColor: c.superficie,
        body: SafeArea(
          child: SingleChildScrollView(
            child: MargenPagina(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 16,
                    children: [
                      EnlaceDiscreto(
                        etiqueta: 'Volver',
                        icono: iconoVolver,
                        onPressed: () => Navigator.maybePop(context),
                      ),
                      EnlaceDiscreto(etiqueta: 'Compartir', icono: iconoCompartir, onPressed: compartir),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: ficha),
                        ),
                      ),
                      const SizedBox(width: 32),
                      SizedBox(
                        width: 420,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: _Mapa(
                                story: _story,
                                conTeselas: widget.conTeselas,
                                alto: 300,
                                margenAtribucion: 0,
                              ),
                            ),
                            if (moderacion != null) ...[const SizedBox(height: 20), moderacion],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final bordes = MediaQuery.paddingOf(context);
    final altoMapa = 232 + bordes.top;
    return Scaffold(
      backgroundColor: c.superficie,
      body: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              sortKey: const OrdinalSortKey(1),
              explicitChildNodes: true,
              child: LayoutBuilder(
                builder: (context, medidas) => SingleChildScrollView(
                  child: Stack(
                    children: [
                      _Mapa(story: _story, conTeselas: widget.conTeselas, alto: altoMapa, margenAtribucion: 22),
                      Padding(
                        padding: EdgeInsets.only(top: altoMapa - 22),
                        child: Container(
                          width: double.infinity,
                          constraints: BoxConstraints(
                            minHeight: (medidas.maxHeight - altoMapa + 22).clamp(0, double.infinity).toDouble(),
                          ),
                          padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bordes.bottom),
                          decoration: BoxDecoration(
                            color: c.superficie,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ficha,
                              if (moderacion != null) ...[const SizedBox(height: 24), moderacion],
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
          // Se pintan encima, pero se leen antes que la historia.
          Positioned(
            top: bordes.top + 12,
            left: 14,
            right: 14,
            child: Semantics(
              sortKey: const OrdinalSortKey(0),
              explicitChildNodes: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _BotonRedondo(etiqueta: 'Volver', icono: iconoVolver, onPressed: () => Navigator.maybePop(context)),
                  _BotonRedondo(etiqueta: 'Compartir', icono: iconoCompartir, onPressed: compartir),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({required this.etiqueta, required this.icono, required this.onPressed});

  final String etiqueta;
  final IconData icono;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [sombraPlaca(c)]),
      child: IconButton(
        tooltip: etiqueta,
        onPressed: onPressed,
        icon: Icon(icono, size: 24, semanticLabel: etiqueta),
        style: IconButton.styleFrom(
          backgroundColor: c.superficie,
          foregroundColor: c.tinta,
          fixedSize: const Size(54, 54),
          shape: const CircleBorder(),
        ),
      ),
    );
  }
}

/// El mapa quieto de dónde pasó; tocarlo lleva al mapa grande.
class _Mapa extends StatelessWidget {
  const _Mapa({required this.story, required this.conTeselas, required this.alto, required this.margenAtribucion});

  final StoryPin story;
  final bool conTeselas;
  final double alto;

  /// Lo que la hoja tapa por abajo.
  final double margenAtribucion;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final medida = Chincheta.medida(elegida: true);
    final lugar = Lugar(id: story.placeId, nombre: story.placeName, punto: story.point, historias: [story]);
    return SizedBox(
      height: alto,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: story.point,
                    initialZoom: story.approximate ? 13 : 17,
                    backgroundColor: c.fondo,
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    if (conTeselas) const FondoMapa(),
                    if (story.approximate) capaZonas(context, [story.point]),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: story.point,
                          width: medida.width,
                          height: medida.height,
                          alignment: Alignment.topCenter,
                          child: Chincheta(lugar: lugar, elegida: true, onTap: null),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Semantics(
              button: true,
              label: 'Ver en el mapa',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => irA(Seccion.mapa, lugarId: story.placeId, punto: story.point),
              ),
            ),
          ),
          Positioned(right: 0, bottom: margenAtribucion, child: const AtribucionMapa()),
        ],
      ),
    );
  }
}

class _Ficha extends StatelessWidget {
  const _Ficha({
    required this.story,
    required this.escuchar,
    required this.onCopiar,
    required this.onCorregir,
    this.onVigilar,
    required this.esAutor,
    required this.busy,
    required this.onRetirar,
    required this.onRestaurar,
    this.onBorrar,
    this.onDenunciar,
    required this.cabeceras,
    this.onQuitarFoto,
  });

  final Map<String, String> cabeceras;
  final Future<void> Function(Foto)? onQuitarFoto;
  final bool esAutor;
  final bool busy;
  final VoidCallback onRetirar;
  final VoidCallback onRestaurar;
  final VoidCallback? onBorrar;
  final VoidCallback? onDenunciar;

  final StoryPin story;
  final bool escuchar;
  final VoidCallback onCopiar;
  final VoidCallback? onCorregir;

  /// Sin valor donde no puede haber avisos.
  final VoidCallback? onVigilar;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final cuerpo = (story.body ?? '').trim();
    final parrafos = cuerpo.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    final licencia = licenciaLlana(story.license);
    final estado = story.published ? null : EstadoSello.deStatus(story.status);
    final narrador = contadaPor(story.narratorName, story.narratorRelation, deceased: story.narratorDeceased);
    final autor = story.authorName?.trim() ?? '';
    final secundario = letra.bodyMedium!.copyWith(fontSize: 17, color: c.piedra);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (esAutor && (story.reviewReason == 'reported' || story.withdrawn)) ...[
          Aviso(
            tono: TonoAviso.aviso,
            titulo: story.withdrawn
                ? 'La has retirado. Solo la ves tú.'
                : 'Alguien ha avisado de un problema. No se ve en el mapa mientras se revisa.',
          ),
          const SizedBox(height: 16),
        ],
        if (story.narratorDeceased || estado != null) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (estado != null) Sello(estado),
              if (story.narratorDeceased) const Sello(EstadoSello.permisoFamilia),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Semantics(
          header: true,
          child: Text(
            story.title,
            style: letra.titleLarge!.copyWith(fontSize: 31, height: 1.15, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 8),
        Text([story.placeName, if (decadeLabel(story.decade) case final epoca?) epoca].join(' · '), style: secundario),
        if (story.approximate) Text('Zona aproximada', style: secundario),
        Text(
          '${story.narratorDeceased ? 'Lo contaba' : 'Lo cuenta'} '
          '${contadaPor(story.narratorName, story.narratorRelation, deceased: false)}.'
          '${autor.isEmpty ? '' : ' Lo guardó $autor.'}',
          style: secundario,
        ),
        if (story.personId case final persona? when (story.narratorName?.trim() ?? '').isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: EnlaceDiscreto(
              etiqueta: 'Más historias de ${story.narratorName!.trim()}',
              onPressed: () => abrirPersona(context, persona),
            ),
          ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: EtiquetaTipo(story.category, color: TipoVisual.de(story.category).texto(Theme.of(context).brightness)),
        ),
        if (story.hasAudio) ...[
          const SizedBox(height: 18),
          Reproductor(url: story.mediaUrls.first, titulo: story.title, narrador: narrador, empezar: escuchar),
        ],
        if (story.fotos.isNotEmpty) ...[
          const SizedBox(height: 18),
          Galeria(fotos: story.fotos, titulo: story.title, cabeceras: cabeceras, onQuitar: onQuitarFoto),
        ],
        if (parrafos.isNotEmpty) ...[
          const SizedBox(height: 20),
          if (story.hasAudio)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Semantics(
                header: true,
                child: Text('Lo que cuenta', style: letra.bodyMedium!.copyWith(fontWeight: FontWeight.w800)),
              ),
            ),
          SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, p) in parrafos.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                    child: Text(p, style: letra.bodyLarge!.copyWith(fontSize: 21, height: 1.5)),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: licenseLabel(story.license)),
              TextSpan(text: ' · ${licencia.nombre}'),
            ],
          ),
          style: letra.bodyMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(licencia.detalle, style: letra.bodySmall!.copyWith(color: c.piedra)),
        const SizedBox(height: 18),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EnlaceDiscreto(
              etiqueta: 'Ver en el mapa',
              icono: LucideIcons.map,
              onPressed: () => irA(Seccion.mapa, lugarId: story.placeId, punto: story.point),
            ),
            if (onVigilar != null)
              EnlaceDiscreto(etiqueta: 'Avisarme de lo nuevo aquí', icono: LucideIcons.bellPlus, onPressed: onVigilar),
            EnlaceDiscreto(etiqueta: 'Copiar el enlace', icono: LucideIcons.link2, onPressed: onCopiar),
          ],
        ),
        const SizedBox(height: 6),
        Text(enlacePublico(story.id).replaceFirst(RegExp(r'^https?://'), ''), style: secundario.copyWith(fontSize: 16)),
        if (onCorregir != null) ...[
          const SizedBox(height: 16),
          BotonPlaca(
            etiqueta: 'Corregir',
            icono: LucideIcons.penLine,
            variante: VarianteBoton.secundario,
            expandir: true,
            onPressed: onCorregir,
          ),
        ],
        if (esAutor && story.published) ...[
          const SizedBox(height: 16),
          BotonPlaca(
            etiqueta: 'Retirar del mapa',
            variante: VarianteBoton.peligroBorde,
            expandir: true,
            onPressed: busy ? null : onRetirar,
          ),
        ],
        if (esAutor && story.withdrawn) ...[
          const SizedBox(height: 16),
          BotonPlaca(
            etiqueta: 'Volver a publicar',
            variante: VarianteBoton.secundario,
            expandir: true,
            onPressed: busy ? null : onRestaurar,
          ),
        ],
        if (onBorrar != null) ...[
          const SizedBox(height: 16),
          BotonPlaca(
            etiqueta: 'Borrar la historia',
            variante: VarianteBoton.peligroBorde,
            expandir: true,
            onPressed: busy ? null : onBorrar,
          ),
        ],
        if (onDenunciar != null) ...[
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: EnlaceDiscreto(etiqueta: 'Avisar de un problema', onPressed: busy ? null : onDenunciar),
          ),
        ],
      ],
    );
  }
}

class _Moderacion extends StatelessWidget {
  const _Moderacion({
    required this.story,
    required this.busy,
    required this.onPublicar,
    required this.onRechazar,
    required this.onRetirar,
    required this.esAutor,
  });

  final StoryPin story;
  final bool esAutor;
  final bool busy;
  final VoidCallback onPublicar;
  final VoidCallback onRechazar;
  final VoidCallback onRetirar;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final letra = Theme.of(context).textTheme;
    final acciones = <Widget>[
      if (story.pending && !story.withdrawn) ...[
        BotonPlaca(
          etiqueta: 'Publicar en el mapa',
          icono: LucideIcons.check,
          tamano: TamanoBoton.medio,
          expandir: true,
          cargando: busy ? 'Guardando…' : null,
          onPressed: onPublicar,
        ),
        BotonPlaca(
          etiqueta: 'Rechazar',
          variante: VarianteBoton.peligroBorde,
          tamano: TamanoBoton.medio,
          expandir: true,
          onPressed: busy ? null : onRechazar,
        ),
      ],
      if (story.published && !esAutor)
        BotonPlaca(
          etiqueta: 'Retirar del mapa',
          variante: VarianteBoton.peligroBorde,
          tamano: TamanoBoton.medio,
          expandir: true,
          onPressed: busy ? null : onRetirar,
        ),
    ];
    if (acciones.isEmpty) return const SizedBox.shrink();
    return CustomPaint(
      painter: BordeSello(color: c.filete, discontinuo: true, grosor: 1.5, radio: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Herramientas de moderación',
              style: letra.bodyMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text('Solo lo ves porque moderas el archivo.', style: letra.bodySmall!.copyWith(color: c.piedra)),
            const SizedBox(height: 10),
            for (final (i, a) in acciones.indexed) ...[if (i > 0) const SizedBox(height: 10), a],
          ],
        ),
      ),
    );
  }
}

/// «Esta historia no está»: el enlace no lleva a ninguna.
class HistoriaNoEsta extends StatelessWidget {
  const HistoriaNoEsta({super.key});

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    return Scaffold(
      backgroundColor: c.superficie,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(LucideIcons.searchX, size: 44, color: c.piedra),
                  const SizedBox(height: 16),
                  const Center(child: TituloPantalla('Esta historia no está')),
                  const SizedBox(height: 10),
                  Text(
                    'Puede que el enlace esté mal copiado o que la hayan retirado del mapa.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: c.piedra),
                  ),
                  const SizedBox(height: 22),
                  BotonPlaca(
                    etiqueta: 'Ir al mapa',
                    icono: LucideIcons.map,
                    expandir: true,
                    onPressed: () {
                      Navigator.of(context).popUntil((ruta) => ruta.isFirst);
                      irA(Seccion.mapa);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «¿Publicar en el mapa?»
Future<bool> confirmarPublicar(BuildContext context, StoryPin story) {
  return confirmar(
    context,
    titulo: '¿Publicar en el mapa?',
    mensaje:
        'Cualquiera podrá ver y escuchar «${story.title}» en ${story.placeName}. Podrás retirarla más adelante si hace falta.',
    si: 'Sí, publicar en el mapa',
  );
}

/// «¿Rechazar esta historia?»
Future<bool> confirmReject(BuildContext context, StoryPin story) {
  return confirmar(
    context,
    titulo: '¿Rechazar esta historia?',
    mensaje: 'No llegará al mapa. Quien la subió lo verá en su cuenta.',
    si: 'Sí, rechazar',
    peligro: true,
  );
}

/// «¿Retirar del mapa?»
Future<bool> confirmarRetirar(BuildContext context, StoryPin story) {
  return confirmar(
    context,
    titulo: '¿Retirar del mapa?',
    mensaje:
        '«${story.title}» dejará de verse en el mapa y su enlace dirá que no está. Quien la subió lo verá en su cuenta.',
    si: 'Sí, retirar del mapa',
    peligro: true,
  );
}

typedef StoryEdit = ({String title, String body, String narratorName, String narratorRelation});

/// Formulario para corregir una historia que sigue en revisión.
Future<StoryEdit?> editStory(BuildContext context, StoryPin story) {
  return showDialog<StoryEdit>(
    context: context,
    barrierColor: VdlColors.of(context).scrim,
    animationStyle: MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null,
    builder: (_) => _StoryEditor(story: story),
  );
}

class _StoryEditor extends StatefulWidget {
  const _StoryEditor({required this.story});

  final StoryPin story;

  @override
  State<_StoryEditor> createState() => _StoryEditorState();
}

class _StoryEditorState extends State<_StoryEditor> {
  late final _title = TextEditingController(text: widget.story.title);
  late final _body = TextEditingController(text: widget.story.body ?? '');
  late final _narrator = TextEditingController(text: widget.story.narratorName ?? '');
  late final _relation = TextEditingController(text: widget.story.narratorRelation ?? '');
  String? _titleError;
  String? _bodyError;

  @override
  void dispose() {
    for (final c in [_title, _body, _narrator, _relation]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final emptyStory = _body.text.trim().isEmpty && widget.story.mediaUrls.isEmpty;
    setState(() {
      _titleError = title.isEmpty ? 'Ponle un título, aunque sea corto.' : null;
      _bodyError = emptyStory ? 'Sin grabación, hace falta el texto para poder publicarla.' : null;
    });
    if (_titleError != null || _bodyError != null) return;
    Navigator.pop<StoryEdit>(context, (
      title: title,
      body: _body.text.trim(),
      narratorName: _narrator.text.trim(),
      narratorRelation: _relation.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return DialogoVdl(
      titulo: 'Corregir la historia',
      acciones: [
        BotonPlaca(etiqueta: 'Guardar la corrección', icono: LucideIcons.check, expandir: true, onPressed: _save),
        BotonPlaca(
          etiqueta: 'Cancelar',
          variante: VarianteBoton.secundario,
          expandir: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CampoTexto(
            etiqueta: 'Título',
            controller: _title,
            maximo: 180,
            error: _titleError,
            onChanged: (_) => _titleError == null ? null : setState(() => _titleError = null),
          ),
          const SizedBox(height: 16),
          CampoTexto(
            etiqueta: 'Lo que cuenta',
            controller: _body,
            lineas: 5,
            error: _bodyError,
            opcional: widget.story.hasAudio,
            onChanged: (_) => _bodyError == null ? null : setState(() => _bodyError = null),
          ),
          const SizedBox(height: 16),
          CampoTexto(etiqueta: 'Nombre de quien la cuenta', controller: _narrator, maximo: 160, opcional: true),
          const SizedBox(height: 16),
          CampoTexto(
            etiqueta: 'Parentesco',
            ayuda: 'Por ejemplo: «abuela», «vecino».',
            controller: _relation,
            maximo: 80,
            opcional: true,
          ),
        ],
      ),
    );
  }
}

/// El enlace público de una historia: en web, el de la dirección por la que
/// se entró; en el móvil, el del sitio web del archivo.
String enlacePublico(String id) {
  const base = String.fromEnvironment('WEB_BASE', defaultValue: 'https://vocesdellugar.org');
  return kIsWeb ? storyLink(id, Uri.base) : '$base${storyPath(id)}';
}
