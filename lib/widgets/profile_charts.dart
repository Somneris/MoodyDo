// Qué hace: Gráficas e indicadores del Perfil: cifras, columnas, barras con
//   objetivo, comparación de periodos y línea de evolución.
// Usado por: screens/profile_screen.dart
// Depende de: theme/app_theme.dart
// Notas: Sin dependencias de gráficas. Todo valor va escrito: el color nunca es la
//   única señal.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Duración con la que crecen las gráficas al aparecer.
const _grow = Duration(milliseconds: 520);

/// Hace crecer un valor de 0 a 1; con "reducir movimiento" aparece directamente.
class _Grow extends StatelessWidget {
  const _Grow({required this.builder});

  final Widget Function(BuildContext context, double progress) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.duration(context, _grow),
    curve: Curves.easeOutCubic,
    builder: (context, value, _) => builder(context, value),
  );
}

/// Indicador numérico destacado.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.onTap, this.icon});

  final String value;
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: AppColors.flame),
                  const SizedBox(width: 2),
                ],
                Text(value, maxLines: 1, style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: 22)),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11.5, height: 1.15),
          ),
        ],
      ),
    );
    return Material(
      color: moody.surfaceSunken,
      borderRadius: BorderRadius.circular(14),
      child: onTap == null
          ? body
          : InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: body),
    );
  }
}

/// Filas de indicadores, tres por fila.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < tiles.length; i += 3) ...[
        if (i > 0) const SizedBox(height: 6),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = i; j < i + 3; j++) ...[
                if (j > i) const SizedBox(width: 6),
                Expanded(child: j < tiles.length ? tiles[j] : const SizedBox.shrink()),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

/// Título pequeño de una gráfica.
class ChartTitle extends StatelessWidget {
  const ChartTitle(this.text, {super.key, this.detail});

  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: AppText.body.copyWith(color: context.moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
        if (detail != null)
          Text(detail!, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: 12)),
      ],
    ),
  );
}

/// Qué falta para poder mostrar un dato. Nunca se rellena con cifras inventadas.
class EmptyHint extends StatelessWidget {
  const EmptyHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: AppSurfaces.sunken(context, radius: 12),
    child: Text(text, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: 12.5)),
  );
}

/// Columnas de un solo tono, cada una con su valor escrito.
class ColumnChart extends StatelessWidget {
  const ColumnChart({super.key, required this.columns, this.height = 84});

  /// Etiqueta, proporción de 0 a 1 (`null` sin datos) y valor escrito.
  final List<(String, double?, String)> columns;
  final double height;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return _Grow(
      builder: (context, progress) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (label, ratio, value) in columns)
            Expanded(
              child: Tooltip(
                message: '$label: $value',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    children: [
                      Text(value, maxLines: 1, style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      SizedBox(
                        height: height,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: math.max(0.03, (ratio ?? 0) * progress),
                            child: Container(
                              width: 22,
                              decoration: BoxDecoration(
                                color: ratio == null ? moody.stroke : AppColors.electricBlue,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(height: 1, color: moody.stroke),
                      const SizedBox(height: 3),
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 11)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Barra del valor real con una marca en el valor ideal. Un solo tono: la
/// identidad la da el nombre escrito, no el color.
class TargetBar extends StatelessWidget {
  const TargetBar({
    super.key,
    required this.label,
    required this.real,
    required this.ideal,
    required this.detail,
    this.onTap,
  });

  final String label;

  /// De 0 a 100.
  final double real;
  final double? ideal;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              Text(detail, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          _Grow(
            builder: (context, progress) => LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return SizedBox(
                  height: 12,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(color: moody.surfaceSunken, borderRadius: BorderRadius.circular(4)),
                      ),
                      Container(
                        height: 8,
                        width: math.max(0, width * (real / 100).clamp(0.0, 1.0) * progress),
                        decoration: BoxDecoration(color: AppColors.electricBlue, borderRadius: BorderRadius.circular(4)),
                      ),
                      if (ideal != null)
                        Positioned(
                          left: (width * (ideal! / 100).clamp(0.0, 1.0) - 1).clamp(0.0, width - 2),
                          child: Container(width: 2, height: 12, color: moody.textPrimary),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: row);
  }
}

/// Leyenda de una gráfica con dos elementos.
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items});

  /// Muestra (ancho y alto) con su color y texto.
  final List<(Size, Color, String)> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Wrap(
      spacing: 12,
      children: [
        for (final (size, color, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size.width,
                height: size.height,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 5),
              Text(label, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: 11.5)),
            ],
          ),
      ],
    ),
  );
}

/// Dos barras finas por fila para comparar dos periodos, con sus valores escritos.
class CompareBars extends StatelessWidget {
  const CompareBars({super.key, required this.rows});

  /// Etiqueta, proporción y texto de cada periodo.
  final List<(String, double, String, double, String)> rows;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget bar(double ratio, Color color, String value, double progress) => Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => Align(
              alignment: Alignment.centerLeft,
              child: Container(
                height: 8,
                width: math.max(2, constraints.maxWidth * ratio.clamp(0.0, 1.0) * progress),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(value, textAlign: TextAlign.right, style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ),
      ],
    );
    return _Grow(
      builder: (context, progress) => Column(
        children: [
          for (final (label, a, aText, b, bText) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 78,
                    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        bar(a, AppColors.electricBlue, aText, progress),
                        const SizedBox(height: 2),
                        bar(b, moody.textMuted, bText, progress),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Línea de un solo tono para una evolución en el tiempo, de 0 a 100.
class TrendLine extends StatelessWidget {
  const TrendLine({super.key, required this.points, this.height = 72});

  /// Etiqueta del punto y valor.
  final List<(String, double)> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return _Grow(
      builder: (context, progress) => SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _TrendPainter(
                  values: [for (final (_, value) in points) value],
                  progress: progress,
                  grid: moody.stroke,
                  line: AppColors.leafDeep,
                  surface: moody.surface,
                ),
              ),
            ),
            // Zonas táctiles por punto, mayores que la marca.
            Row(
              children: [
                for (final (label, value) in points)
                  Expanded(
                    child: Tooltip(
                      message: '$label: ${value.round()} %',
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.progress,
    required this.grid,
    required this.line,
    required this.surface,
  });

  final List<double> values;
  final double progress;
  final Color grid;
  final Color line;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final level in const [0.0, 0.5, 1.0]) {
      final y = 4 + (size.height - 8) * level;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.isEmpty) return;
    final step = size.width / values.length;
    Offset at(int i) => Offset(
      step * (i + 0.5),
      4 + (size.height - 8) * (1 - (values[i] / 100).clamp(0.0, 1.0)),
    );
    final visible = (values.length * progress).ceil().clamp(1, values.length);
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < visible; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    // Solo se marca el último punto: el valor más reciente.
    if (visible == values.length) {
      final last = at(values.length - 1);
      canvas.drawCircle(last, 5, Paint()..color = surface);
      canvas.drawCircle(last, 4, Paint()..color = line);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.progress != progress || old.values != values;
}
