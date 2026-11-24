// Qué hace: 9 · Cómo se calcula la calidad de planificación (PI1).
// Usado por: pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/indicadores_de_progreso.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart
import 'indicadores_principales.dart' show qualityColor;
import 'package:flutter/material.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/escala.dart';
import '../../../algoritmo/indicadores_de_progreso.dart';
import '../../../comun/diseno/tema.dart';

/// Resumen de la calidad: el valor en palabras, el porcentaje y por qué.
/// PI1: cómo se calcula, en grande («18 de 22 = 82 %»), el registro y los
/// niveles con su porcentaje (el actual resaltado).
class QualitySummary extends StatelessWidget {
  const QualitySummary({super.key, required this.quality});

  final PlanningQuality quality;

  static const _levels = [('Muy bien', 85), ('Bien', 70), ('Mejorable', 55), ('Regular', 40), ('No muy bien', 0)];

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final rate = quality.rate;
    final green = qualityColor(quality.label, moody.isDark);
    return Container(
      key: const ValueKey('quality-summary'),
      padding: context.pad(14, 12, 14, 12),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        children: [
          Text('Cómo se calcula', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
          if (rate != null)
            Text(
              '${quality.onPlan.length} de ${quality.total} = ${(rate * 100).round()} %',
              key: const ValueKey('quality-formula'),
              style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(22)),
            ),
          SizedBox(height: context.px(4)),
          Text(quality.summary, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          SizedBox(height: context.px(10)),
          for (final (name, from) in _levels)
            Container(
              margin: EdgeInsets.only(bottom: context.px(3)),
              padding: context.pad(10, 5, 10, 5),
              decoration: BoxDecoration(
                color: name == quality.label ? green.withValues(alpha: .14) : Colors.transparent,
                borderRadius: BorderRadius.circular(context.px(9)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(name, style: AppText.body.copyWith(color: name == quality.label ? green : moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11)))),
                  Text(from == 0 ? 'menos de 40 %' : 'desde $from %', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// La comparación con el periodo anterior: lo completado en cada uno.
class QualityComparison extends StatelessWidget {
  const QualityComparison({super.key, required this.current, required this.before, required this.month});

  final PeriodCount current;
  final PeriodCount before;
  final bool month;

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  static String _range(PeriodCount c) {
    String day(DateTime d) => '${d.day} ${_months[d.month - 1]}';
    return c.from == c.to ? day(c.from) : '${day(c.from)} – ${day(c.to)}';
  }

  String get _text {
    final previous = month ? 'el mes pasado' : 'la semana pasada';
    if (before.total < 3) return 'Todavía no hay suficientes actividades de ${month ? 'los 30 días anteriores' : previous} para comparar.';
    if (current.total < 3) return 'Todavía hay muy pocas actividades ${month ? 'en estos días' : 'esta semana'} para comparar.';
    final change = ((current.done / current.total - before.done / before.total) * 100).round();
    if (change == 0) return 'Completas lo mismo que $previous.';
    return 'Completas ${change.abs()} puntos ${change > 0 ? 'más' : 'menos'} que $previous.';
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    Widget bar(String name, PeriodCount c, Color color) {
      final rate = c.total == 0 ? 0.0 : c.done / c.total;
      return Padding(
        padding: EdgeInsets.only(top: context.px(9)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11))),
                ),
                Text(c.total == 0 ? 'sin datos' : '${c.done} de ${c.total} · ${(rate * 100).round()} %', style: AppText.pill.copyWith(color: moody.textSecondary, fontSize: context.px(10))),
              ],
            ),
            Text(_range(c), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5))),
            SizedBox(height: context.px(4)),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: rate, minHeight: context.px(6), color: color, backgroundColor: moody.textPrimary.withValues(alpha: .08)),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('quality-comparison'),
      padding: context.pad(14, 12, 14, 12),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Comparación', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
          SizedBox(height: context.px(3)),
          Text(_text, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5))),
          bar(month ? 'Estos 30 días' : 'Esta semana', current, green),
          bar(month ? 'Los 30 anteriores' : 'La semana pasada', before, moody.textMuted),
          SizedBox(height: context.px(8)),
          Text('Compara lo que completaste de lo planificado, en los mismos días. Lo de hoy no cuenta hasta mañana.', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5))),
        ],
      ),
    );
  }
}
