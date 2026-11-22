// Qué hace: 3 · «Ver por qué» (CD1, CD2, CD4) y «¿Cómo decido?» (CD3): la nota
//   pilar por pilar y la explicación en palabras.
// Usado por: pantallas/s03_planificar/conversacion.dart
// Depende de: algorithm/placement_advisor.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s00_lenguaje_visual/ventanas.dart, services/haptics.dart,
//   services/time_format.dart
import 'package:flutter/material.dart';

import '../../algorithm/placement_advisor.dart';
import '../../services/haptics.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/ventanas.dart';

/// Un lugar propuesto: día y jornada, por qué, el hueco y su nota.
class PlacementCard extends StatelessWidget {
  const PlacementCard({
    super.key,
    required this.placement,
    required this.today,
    required this.best,
    required this.bestScore,
    required this.selected,
    required this.onTap,
    required this.onWhy,
    this.onChoose,
  });

  final Placement placement;
  final DateTime today;
  final bool best;
  final double bestScore;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onWhy;
  final VoidCallback? onChoose;

  static String dayLabel(DateTime day, DateTime today) {
    final diff = DateTime(day.year, day.month, day.day).difference(today).inDays;
    const names = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    return '${names[day.weekday - 1]} ${day.day}';
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final gap = bestScore - placement.score;
    final tag = best
        ? 'Mejor opción'
        : gap < PlacementAdvisor.recommendGap
        ? 'Posible'
        : 'Menos conveniente';
    final base = moody.isDark ? const Color(0xFF10141C) : const Color(0xFFECEFF4);
    final title = '${dayLabel(placement.day, today)} ${placement.part.phrase.replaceFirst('en la ', 'por la ')}';
    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: best ? [BoxShadow(color: AppColors.leaf.withValues(alpha: .38), blurRadius: 24, spreadRadius: -6, offset: const Offset(0, 10))] : null,
      ),
      child: Material(
        color: best ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .13), base) : base,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected ? AppColors.leafDeep : (best ? AppColors.leafDeep.withValues(alpha: .7) : moody.stroke),
            width: selected ? 2.2 : (best ? 1.5 : 1),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Haptics.selection();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: best ? AppColors.leafDeep : moody.surfaceSunken, borderRadius: BorderRadius.circular(99)),
                      child: Text(
                        '$tag · ${placement.pillars.label}',
                        key: ValueKey('placement-score-${placement.gap.start.toIso8601String()}'),
                        style: AppText.caption.copyWith(color: best ? Colors.white : moody.textSecondary, fontWeight: FontWeight.w800, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _capitalize(placement.position.replaceFirst('con la jornada libre', 'jornada libre')),
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5),
                ),
                Text(
                  'Libre de ${TimeFormat.clock(placement.gap.start)} a ${TimeFormat.clock(placement.gap.end)}',
                  style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12),
                ),
                if (best)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text.rich(TextSpan(children: [const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.eco_rounded, size: 14, color: AppColors.leafDeep))), const TextSpan(text: 'Te recomiendo esta')]), style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800))),
                        GestureDetector(
                          key: const ValueKey('placement-why-link'),
                          onTap: onWhy,
                          child: Text(
                            'Ver por qué',
                            style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, decoration: TextDecoration.underline),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _capitalize(String text) => text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// «Ver por qué»: la nota de cada opción, con la recomendada marcada, y la
/// suma de la elegida pilar por pilar. Si no es la recomendada, al lado va
/// cuánto le falta en cada pilar.
Future<void> showWhy(BuildContext context, {required List<Placement> options, required int selected, required int best, required DateTime today}) => showMoodyDialog<void>(
  context,
  maxWidth: 520,
  builder: (_) => _WhySheet(options: options, initial: selected, best: best, today: today),
);

class _WhySheet extends StatefulWidget {
  const _WhySheet({required this.options, required this.initial, required this.best, required this.today});

  final List<Placement> options;
  final int initial;
  final int best;
  final DateTime today;

  @override
  State<_WhySheet> createState() => _WhySheetState();
}

class _WhySheetState extends State<_WhySheet> {
  late int _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final chosen = widget.options[_selected];
    final best = widget.options[widget.best];
    final compare = _selected != widget.best;
    // Los pilares que dan lo mismo en todas las opciones no deciden.
    bool same(int number) => widget.options.every((o) => o.pillars.pillar(number).points == chosen.pillars.pillar(number).points);
    String delta(double value) => value == 0 ? '0' : '${value > 0 ? '+' : '−'}${formatScore(value.abs())}';
    return SheetScaffold(
      key: const ValueKey('why-sheet'),
      title: compare ? 'Por qué quedó debajo' : 'Por qué te la recomiendo',
      children: [
        for (final (i, option) in widget.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: i == _selected ? AppColors.leaf.withValues(alpha: .12) : moody.surfaceSunken,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: i == _selected ? AppColors.leafDeep : Colors.transparent, width: 1.6),
              ),
              child: InkWell(
                key: ValueKey('why-option-$i'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selected = i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${PlacementCard.dayLabel(option.day, widget.today)} ${option.part.phrase.replaceFirst('en la ', 'por la ')}',
                          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (i == widget.best)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.leafDeep, borderRadius: BorderRadius.circular(99)),
                          child: Text('Recomendada', style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 10.5)),
                        ),
                      Text(option.pillars.label, style: AppText.headline.copyWith(color: i == _selected ? AppColors.leafDeep : moody.textPrimary, fontSize: 17)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (compare)
          Align(
            alignment: Alignment.centerRight,
            child: Text('Puntos · frente a la recomendada', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: 11)),
          ),
        _row(context, '1', 'Disponibilidad', 'Cabe: libre de ${TimeFormat.clock(chosen.gap.start)} a ${TimeFormat.clock(chosen.gap.end)}', 'Sí', compare ? '—' : null, false),
        for (final p in chosen.pillars.pillars)
          _row(
            context,
            '${p.number}',
            p.name,
            p.reason,
            formatScore(p.points),
            compare ? delta(p.points - best.pillars.pillar(p.number).points) : null,
            same(p.number),
          ),
        const Divider(height: 18),
        _row(context, '', 'Total', '', chosen.pillars.label, compare ? delta(chosen.score - best.score) : null, false, bold: true),
        const SizedBox(height: 8),
        Text(
          'Cada pilar da puntos fijos según una tabla y la suma va de 0 a 10. Lo que da lo mismo en todas las opciones va en gris: no decide.',
          style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, String n, String name, String reason, String points, String? delta, bool same, {bool bold = false}) {
    final moody = context.moody;
    final color = same ? moody.textMuted : moody.textPrimary;
    return Padding(
      key: n.isEmpty ? const ValueKey('why-total') : ValueKey('why-pillar-$n'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 18, child: Text(n, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(reason.isEmpty ? name : reason, style: AppText.body.copyWith(color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: 13.5)),
                if (same) Text('Igual en todas: no decide', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11)),
              ],
            ),
          ),
          SizedBox(width: 38, child: Text(points, textAlign: TextAlign.right, style: AppText.pill.copyWith(color: color, fontSize: bold ? 15 : 13.5))),
          if (delta != null)
            SizedBox(
              width: 46,
              child: Text(
                delta,
                textAlign: TextAlign.right,
                style: AppText.pill.copyWith(color: delta.startsWith('−') ? const Color(0xFFC46A00) : moody.textMuted, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

/// «¿Cómo decido?»: cómo decide Moody en este paso, en palabras.
Future<void> showHowDecide(BuildContext context, {bool reschedule = false}) => showMoodyDialog<void>(
  context,
  maxWidth: 520,
  builder: (_) {
    final moody = context.moody;
    final steps = [
      'Descarto lo que no cabe: tu sueño, tus rutinas, lo ocupado y lo que ya pasó.',
      if (reschedule) 'Busco en los próximos 7 días, y nunca te propongo el lugar donde ya está.',
      'Califico cada hueco libre de 0 a 10 con 8 pilares.',
      'Lo que más pesa es la energía que te quedaría en ese momento, y si cae en tu franja productiva.',
      'Te marco el de mayor nota como recomendado. Tú eliges y pones la hora.',
    ];
    return SheetScaffold(
      key: const ValueKey('how-sheet'),
      title: reschedule ? 'Así decido dónde moverla' : 'Así decido dónde ponerla',
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: moody.surfaceSunken),
                  child: Text('${i + 1}', style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 12)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(step, style: AppText.body.copyWith(color: moody.textPrimary))),
              ],
            ),
          ),
        Text(
          'Todo lo explico con más detalle en Cuenta › ¿Cómo funciona Moody?',
          style: AppText.caption.copyWith(color: moody.textMuted),
        ),
      ],
    );
  },
);
