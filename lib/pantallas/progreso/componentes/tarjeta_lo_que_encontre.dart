// Qué hace: 9 · Una tarjeta de «Lo que encontré» (PM1–PM9) y lo que falta sin datos
//   (PR3).
// Usado por: pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/lo_que_encontre.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
import 'lo_que_encontre.dart';
import 'package:flutter/material.dart';
import '../../../algoritmo/lo_que_encontre.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// `.find` de la propuesta de diseño: el tipo («Mejorar», «Va bien»), el título, la cifra
/// grande, las dos cifras a comparar o el orden, el consejo y su acción.
class ModuleCard extends StatelessWidget {
  const ModuleCard({super.key, required this.module});

  final ProgressModule module;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    const amber = Color(0xFFFF8A1F);
    final warn = !module.good;
    final glow = module.code == 'PM9' ? null : (warn ? const Color(0xFFFF8A1F) : AppColors.leaf);
    final tone = warn ? (moody.isDark ? AppColors.amber : amber) : green;
    return Container(
      padding: context.pad(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: MoodySurface.card(context),
        borderRadius: BorderRadius.circular(context.px(18)),
        border: glow == null ? null : Border.all(color: glow.withValues(alpha: .4)),
        boxShadow: [
          if (glow != null) BoxShadow(color: glow.withValues(alpha: .45), blurRadius: context.px(28), spreadRadius: -context.px(12), offset: Offset(0, context.px(12))),
          ...?MoodySurface.shadow(context),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(module.kicker.toUpperCase(), style: AppText.caption.copyWith(color: module.code == 'PM9' ? moody.textMuted : tone, fontWeight: FontWeight.w800, letterSpacing: context.px(.7), fontSize: context.px(8.5))),
              ),
              if (module.isNew) Text('NUEVO', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(8.5))),
            ],
          ),
          SizedBox(height: context.px(2)),
          Text(module.title, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(15), height: 1.2)),
          if (module.big != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(6)),
              child: Text(module.big!, key: ValueKey('module-big-${module.code}'), style: AppText.headline.copyWith(color: module.good ? green : tone, fontSize: context.px(18), height: 1.15)),
            ),
          if (module.pair case final pair?)
            Padding(
              padding: EdgeInsets.only(top: context.px(8)),
              child: Row(
                children: [
                  Expanded(child: _PairBox(label: pair.leftLabel, value: pair.left, color: pair.leftGood ? green : tone)),
                  SizedBox(width: context.px(6)),
                  Expanded(child: _PairBox(label: pair.rightLabel, value: pair.right, color: pair.rightGood ? green : tone)),
                ],
              ),
            ),
          if (module.text != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(4)),
              child: Text(module.text!, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10))),
            ),
          if (module.bars.isNotEmpty)
            // `.bars`: el puesto, el nombre y una barra con el tiempo dedicado.
            Padding(
              padding: EdgeInsets.only(top: context.px(7)),
              child: Column(
                children: [
                  for (final (place, name, ratio) in module.bars)
                    Padding(
                      padding: EdgeInsets.only(bottom: context.px(4)),
                      child: Row(
                        children: [
                          SizedBox(
                            width: context.px(20),
                            child: Text(place, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
                          ),
                          SizedBox(
                            width: context.px(78),
                            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(10))),
                          ),
                          SizedBox(width: context.px(6)),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: ratio.clamp(0.04, 1.0),
                                minHeight: context.px(6),
                                backgroundColor: moody.textPrimary.withValues(alpha: .07),
                                color: module.good ? AppColors.leaf : AppColors.amber,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (module.tip != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(8)),
              child: Text(module.tip!, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(12))),
            ),
          if (module.action != ModuleAction.none && module.actionLabel != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(8)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: context.px(150),
                  child: module.code == 'PM9'
                      ? MoodyButton.secondary(key: ValueKey('module-action-${module.code}'), label: module.actionLabel!, onPressed: () => runModuleAction(context, module))
                      : MoodyButton(key: ValueKey('module-action-${module.code}'), label: module.actionLabel!, onPressed: () => runModuleAction(context, module)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PairBox extends StatelessWidget {
  const _PairBox({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.pad(8, 8, 8, 8),
    decoration: BoxDecoration(color: MoodySurface.background(context), borderRadius: BorderRadius.circular(context.px(12))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption.copyWith(color: context.moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9))),
        Text(value, style: AppText.headline.copyWith(color: color, fontSize: context.px(16))),
      ],
    ),
  );
}

/// PR3 · Sin datos todavía: cuánto falta para que Moody pueda decir algo.
class ModulesNeedData extends StatelessWidget {
  const ModulesNeedData({super.key, required this.resolved, required this.days});

  final int resolved;
  final int days;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget bar(String label, int value, int goal, Key key) => Padding(
      padding: EdgeInsets.only(top: context.px(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: $value de $goal', key: key, style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(10.5))),
          SizedBox(height: context.px(4)),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: (value / goal).clamp(0, 1), minHeight: context.px(7), color: AppColors.leaf, backgroundColor: MoodySurface.raised(context)),
          ),
        ],
      ),
    );
    return Container(
      key: const ValueKey('modules-need-data'),
      padding: context.pad(14, 12, 14, 14),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aún te estoy conociendo', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(15))),
          Text('No invento conclusiones: necesito un poco más de uso para decirte algo cierto.', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          bar('Días de uso', days.clamp(0, ProgressModules.minDays), ProgressModules.minDays, const ValueKey('need-days')),
          bar('Actividades resueltas', resolved.clamp(0, ProgressModules.minResolved), ProgressModules.minResolved, const ValueKey('need-resolved')),
        ],
      ),
    );
  }
}
