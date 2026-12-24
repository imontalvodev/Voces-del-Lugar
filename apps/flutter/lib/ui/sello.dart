import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:voces/story_format.dart';
import 'package:voces/theme/tipos.dart';
import 'package:voces/theme/vdl_colors.dart';
import 'package:voces/ui/placa.dart';

IconData iconoTipo(String categoria) => TipoVisual.de(categoria).icono;

/// Chip para elegir o filtrar el tipo de historia. Con [categoria] nula es «Todas».
class ChipTipo extends StatelessWidget {
  const ChipTipo({super.key, required this.categoria, required this.elegido, required this.onPressed});

  final String? categoria;
  final bool elegido;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final color = elegido ? c.superficie : c.tinta;
    final icono = elegido ? LucideIcons.check : (categoria == null ? null : iconoTipo(categoria!));
    final colorIcono = elegido || categoria == null
        ? color
        : TipoVisual.de(categoria!).texto(Theme.of(context).brightness);
    return PlacaPulsable(
      onPressed: onPressed,
      seleccionado: elegido,
      color: elegido ? c.tinta : c.superficie,
      borde: elegido ? c.tinta : c.borde,
      anchoBorde: 1.5,
      radio: 24,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[Icon(icono, size: 18, color: colorIcono), const SizedBox(width: 8)],
          Text(
            categoria == null ? 'Todas' : categoryLabel(categoria!),
            style: Theme.of(context).textTheme.bodySmall!
                .copyWith(color: color, height: 1.2, fontWeight: elegido ? FontWeight.w800 : FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Tipo de historia: icono y nombre.
class EtiquetaTipo extends StatelessWidget {
  const EtiquetaTipo(this.categoria, {super.key, this.color});

  final String categoria;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tinta = color ?? DefaultTextStyle.of(context).style.color;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(iconoTipo(categoria), size: 17, color: tinta),
        const SizedBox(width: 6),
        Flexible(
          child: Text(categoryLabel(categoria), style: Theme.of(context).textTheme.bodySmall!.copyWith(color: tinta)),
        ),
      ],
    );
  }
}

enum EstadoSello {
  enRevision('En revisión', LucideIcons.hourglass, discontinuo: true),
  publicada('Publicada', LucideIcons.circleCheck),
  rechazada('Rechazada', LucideIcons.x),
  retirada('Retirada', LucideIcons.eyeOff, discontinuo: true),
  permisoFamilia('Permiso de la familia', LucideIcons.check),
  pendienteSubir('Pendiente de subir', LucideIcons.cloudUpload, discontinuo: true);

  const EstadoSello(this.nombre, this.icono, {this.discontinuo = false});

  final String nombre;
  final IconData icono;
  final bool discontinuo;

  Color color(VdlColors c) {
    return switch (this) {
      enRevision => c.ocreTinta,
      publicada => c.verde,
      rechazada => c.peligro,
      permisoFamilia => c.verde,
      retirada => c.piedra,
      pendienteSubir => c.acento,
    };
  }

  static EstadoSello? deStatus(String status) {
    return switch (status) {
      'published' => publicada,
      'pending_review' => enRevision,
      'rejected' => rechazada,
      _ => null,
    };
  }
}

/// Sello de estado: píldora de fondo suave con icono y palabra. En revisión,
/// retirada y pendiente de subir llevan además borde discontinuo.
class Sello extends StatelessWidget {
  const Sello(this.estado, {super.key, this.grande = false});

  final EstadoSello estado;
  final bool grande;

  @override
  Widget build(BuildContext context) {
    final c = VdlColors.of(context);
    final color = estado.color(c);
    return Semantics(
      label: 'Estado: ${estado.nombre}',
      excludeSemantics: true,
      child: CustomPaint(
        key: const Key('sello-borde'),
        foregroundPainter: estado.discontinuo ? BordeSello(color: color, discontinuo: true) : null,
        child: Container(
          key: const Key('sello-fondo'),
          decoration: BoxDecoration(
            color: Color.alphaBlend(color.withValues(alpha: 0.12), c.superficie),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: grande
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
              : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(estado.icono, size: grande ? 18 : 16, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  estado.nombre,
                  style: Theme.of(context).textTheme.bodySmall!
                      .copyWith(fontSize: grande ? 16 : 15, height: 1.15, fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Borde liso o discontinuo: el de los sellos, los bloques de carga y el
/// estado vacío.
class BordeSello extends CustomPainter {
  BordeSello({required this.color, required this.discontinuo, this.grosor = 2, this.radio = 14});

  final Color color;
  final bool discontinuo;
  final double grosor;
  final double radio;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;
    final caja = RRect.fromRectAndRadius((Offset.zero & size).deflate(grosor / 2), Radius.circular(radio));
    if (!discontinuo) {
      canvas.drawRRect(caja, pincel);
      return;
    }
    final trazo = grosor * 2.5;
    for (final PathMetric tramo in (Path()..addRRect(caja)).computeMetrics()) {
      for (var d = 0.0; d < tramo.length; d += trazo * 1.8) {
        canvas.drawPath(tramo.extractPath(d, math.min(d + trazo, tramo.length)), pincel);
      }
    }
  }

  @override
  bool shouldRepaint(BordeSello old) =>
      old.color != color || old.discontinuo != discontinuo || old.grosor != grosor || old.radio != radio;
}
