// Qué hace: 8 · Cómo vas en una categoría: la tarjeta que reemplazó a su página
//   aparte.
// Usado por: pantallas/listas/pantallas/lista_de_categoria.dart
// Depende de: algoritmo/conclusiones.dart, algoritmo/memoria_por_categoria.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   estado/controlador_de_la_app.dart, modelos/categoria.dart, modelos/perfil.dart,
//   paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/conclusiones.dart';
import '../../../algoritmo/memoria_por_categoria.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../modelos/categoria.dart';
import '../../../modelos/perfil.dart';

/// «Cómo vas en Estudio»: lo justo, con el estilo de Progreso. Tres cifras y
/// lo que Moody notó; sin datos, no aparece.
class CategoryPulse extends StatelessWidget {
  const CategoryPulse({super.key, required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final stats = CategoryMemory(controller.profile).statsFor(category) ?? CategoryStats(category: category);
    final rate = stats.completionRate;
    if (rate == null || stats.completed + stats.notDone < 3) return const SizedBox.shrink();
    final color = TaskLabels.categoryColor(category);
    final insight = const InsightEngine().forCategory(stats).firstOrNull;
    final period = ProductivePeriod.values.where((p) => p.name == stats.bestPeriod).firstOrNull;
    final minutes = stats.averageActualMinutes;
    final figures = [
      ('${(rate * 100).round()} %', 'cumples'),
      (minutes == null ? '—' : (minutes < 60 ? '${minutes.round()} min' : '${(minutes / 60).toStringAsFixed(minutes % 60 < 6 ? 0 : 1).replaceAll('.', ',')} h'), 'sueles tardar'),
      (period?.label.replaceFirst('Durante la ', '').replaceFirst('Durante el ', '') ?? '—', 'tu mejor franja'),
    ];
    return Container(
      key: const ValueKey('category-pulse'),
      padding: context.pad(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: MoodySurface.card(context),
        borderRadius: BorderRadius.circular(context.px(18)),
        border: Border.all(color: color.withValues(alpha: .35)),
        boxShadow: MoodySurface.shadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(TaskLabels.categoryIcon(category), size: context.px(13), color: color),
              SizedBox(width: context.px(6)),
              Expanded(child: Text('Cómo vas en $category', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(13)))),
            ],
          ),
          SizedBox(height: context.px(9)),
          Row(
            children: [
              for (final (value, label) in figures)
                Expanded(
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value, maxLines: 1, style: AppText.headline.copyWith(color: color, fontSize: context.px(15), fontWeight: FontWeight.w800)),
                      ),
                      Text(label, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9))),
                    ],
                  ),
                ),
            ],
          ),
          if (insight != null) ...[
            SizedBox(height: context.px(9)),
            Text(insight.text, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11))),
          ],
        ],
      ),
    );
  }
}
