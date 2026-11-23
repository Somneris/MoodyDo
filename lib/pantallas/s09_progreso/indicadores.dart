// Qué hace: 9 · Páginas de los indicadores (PI1–PI3).
// Usado por: pantallas/s09_progreso/progreso.dart,
//   pantallas/s09_progreso/racha.dart, pantallas/s09_progreso/racha_del_dia.dart
// Depende de: models/task.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s08_listas/hoja_lista.dart,
//   pantallas/s08_listas/piezas.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/luz.dart';

import '../s08_listas/piezas.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../models/task.dart';
import '../s00_lenguaje_visual/movimiento.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/hoja_lista.dart' show ActivityEntry;
import '../s00_lenguaje_visual/componentes.dart';

/// Página completa de un indicador del Perfil: una cabecera grande con su
/// icono animado, la cifra, la explicación en palabras, el resumen y las
/// listas de actividades que la justifican (con iconos).
class IndicatorPage extends StatelessWidget {
  const IndicatorPage({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.sections,
    required this.onOpen,
    this.explanation,
    this.summary,
    this.trailing,
    this.collapsed = false,
    this.empty = 'Aún no hay actividades que mostrar.',
    this.flame = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String? explanation;
  final Widget? summary;
  final List<(String, List<ActivityEntry>)> sections;
  final void Function(Task task) onOpen;
  final Widget Function(BuildContext context)? trailing;

  /// Las listas empiezan plegadas.
  final bool collapsed;
  final String empty;

  /// La racha activa: el icono brilla como una llama.
  final bool flame;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final visible = sections.where((section) => section.$2.isNotEmpty).toList();
    // PI1–PI3: la luz de su color, el título grande y la cifra sobre la luz.
    final tone = title.startsWith('Calidad') ? StageTone.purple : (flame || title.startsWith('Racha') ? StageTone.orange : StageTone.blue);
    return ListPage(
      key: ValueKey('indicator-page-$title'),
      title: title,
      tone: tone,
      band: .55,
      children: [
        Center(
          child: GlowingIcon(icon: icon, color: Colors.white, size: context.px(46), flame: flame),
        ),
        SizedBox(height: context.px(6)),
        Center(
          child: GlowingNumber(value: value, color: Colors.white, fontSize: context.px(30)),
        ),
        Center(
          child: Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w900, letterSpacing: context.px(.8), fontSize: context.px(9.5)),
          ),
        ),
        if (explanation != null) ...[
          const SizedBox(height: 14),
          Text(
            explanation!,
            key: const ValueKey('indicator-explanation'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .92), fontSize: context.px(11), height: 1.35),
          ),
        ],
        if (summary != null) ...[const SizedBox(height: 14), summary!],
        const SizedBox(height: 16),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              empty,
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary),
            ),
          ),
        for (final (name, entries) in visible)
          if (collapsed)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: ValueKey('section-$name'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                childrenPadding: EdgeInsets.zero,
                title: Text(
                  name,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8)),
                ),
                trailing: Text('${entries.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                children: [for (final entry in entries) _EntryTile(entry: entry, onOpen: onOpen)],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8)),
                    ),
                  ),
                  Text('${entries.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                ],
              ),
            ),
            for (final entry in entries) _EntryTile(entry: entry, onOpen: onOpen),
          ],
        if (trailing != null) ...[const SizedBox(height: 8), Center(child: trailing!(context))],
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onOpen});

  final ActivityEntry entry;
  final void Function(Task task) onOpen;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = TaskLabels.categoryColor(entry.category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: moody.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: entry.task == null ? null : () => onOpen(entry.task!),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)),
                  child: Icon(entry.icon ?? TaskLabels.categoryIcon(entry.category), size: 17, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.2)),
                      ),
                      Text(
                        entry.detail,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9)),
                      ),
                    ],
                  ),
                ),
                if (entry.task != null) Icon(Icons.chevron_right_rounded, size: 18, color: moody.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un icono grande que flota (como respirando) con un halo de su color. Con
/// [flame] el halo pulsa en ámbar y naranja y suben chispas, como una llama.
/// Con [dim] queda gris y quieto (la racha apagada).
class GlowingIcon extends StatefulWidget {
  const GlowingIcon({super.key, required this.icon, required this.color, this.size = 40, this.flame = false, this.dim = false, this.phase = 0});

  final IconData icon;
  final Color color;
  final double size;
  final bool flame;
  final bool dim;

  /// Desfase de la flotación (0–1).
  final double phase;

  @override
  State<GlowingIcon> createState() => _GlowingIconState();
}

class _GlowingIconState extends State<GlowingIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context) && !widget.dim) {
      if (!_time.isAnimating) _time.repeat();
    } else {
      _time
        ..stop()
        ..value = 0.25;
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return AnimatedBuilder(
      animation: _time,
      builder: (context, _) {
        final t = (_time.value + widget.phase) % 1;
        final wave = math.sin(t * 2 * math.pi);
        final float = widget.dim ? 0.0 : wave * size * 0.07;
        final glow = widget.dim ? 0.0 : (widget.flame ? 0.55 + 0.35 * (0.5 + 0.5 * math.sin(t * 4 * math.pi)) : 0.35 + 0.15 * wave);
        final color = widget.dim ? context.moody.textMuted : widget.color;
        return Transform.translate(
          offset: Offset(0, float),
          child: SizedBox.square(
            dimension: size * 1.7,
            child: CustomPaint(
              painter: _HaloPainter(color: color, glow: glow, flame: widget.flame && !widget.dim, t: t),
              child: Center(
                child: widget.flame && !widget.dim
                    ? ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (rect) => const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [AppColors.red, AppColors.flame, AppColors.amber, Color(0xFFFFF1B8)],
                        ).createShader(rect),
                        child: Icon(widget.icon, size: size),
                      )
                    : Icon(widget.icon, size: size, color: color),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.color, required this.glow, required this.flame, required this.t});

  final Color color;
  final double glow;
  final bool flame;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (glow <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final halo = flame ? AppColors.flame : color;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            halo.withValues(alpha: 0.42 * glow),
            halo.withValues(alpha: 0.12 * glow),
            halo.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    if (!flame) return;
    // Chispas que suben y se apagan.
    for (var i = 0; i < 6; i++) {
      final seed = (math.sin(i * 12.9898) * 43758.5453) % 1;
      final phase = (t * (0.8 + 0.3 * (i % 3)) + seed.abs()) % 1;
      final x = center.dx + (seed - 0.5) * radius * 0.9 + math.sin(phase * 6 + i) * 3;
      final y = center.dy + radius * 0.35 - phase * radius * 1.1;
      final fade = math.sin(phase * math.pi);
      canvas.drawCircle(Offset(x, y), 1.6 + (i % 2), Paint()..color = AppColors.amber.withValues(alpha: 0.8 * fade));
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.glow != glow || old.t != t || old.color != color || old.flame != flame;
}

/// Una cifra grande con un degradado de su color y un brillo suave.
class GlowingNumber extends StatelessWidget {
  const GlowingNumber({super.key, required this.value, required this.color, this.fontSize = 30, this.dim = false});

  final String value;
  final Color color;
  final double fontSize;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final base = dim ? context.moody.textMuted : color;
    final style = AppText.metric.copyWith(fontSize: fontSize, fontWeight: FontWeight.w900, color: Colors.white);
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(base, Colors.white, 0.35)!, base]).createShader(rect),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, maxLines: 1, style: style),
      ),
    );
  }
}
