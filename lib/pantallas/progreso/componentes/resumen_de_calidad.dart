// Qué hace: 9 · Cómo se calcula la calidad de planificación (PI1).
// Usado por: pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/indicadores_de_progreso.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart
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
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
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
