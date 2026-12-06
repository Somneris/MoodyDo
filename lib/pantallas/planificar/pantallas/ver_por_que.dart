// Qué hace: 3 · «Ver por qué» (CD1, CD2, CD4) y «¿Cómo decido?» (CD3): la nota
//   pilar por pilar y la explicación en palabras.
// Usado por: pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart
// Depende de: algoritmo/recomendar_lugar.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/abrir_sesion_con_moody.dart,
//   pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/planificar/pantallas/Busco en los próximos 7 días, y nunca te
//   propongo el lugar donde ya está., servicios/formato_de_hora.dart,
//   servicios/vibracion.dart
import '../../../comun/componentes/cambio_rodante.dart' show boldSpan;
import 'package:flutter/material.dart';

import '../../../algoritmo/recomendar_lugar.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import '../../como_funciona/pantallas/como_funciona_moody.dart' show openHowSection;
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/escala.dart';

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

  /// `.opt` de la propuesta de diseño: el lugar y su etiqueta con la nota, por qué, el
  /// hueco libre y, en la mejor, «Te recomiendo esta · Ver por qué». Al
  /// tocarla se marca y aparece «Elegir y poner la hora» (U1b).
  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final gap = bestScore - placement.score;
    final tag = best
        ? 'Mejor opción'
        : gap < PlacementAdvisor.recommendGap
        ? 'Posible'
        : 'Menos conveniente';
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    final base = MoodySurface.card(context);
    final radius = BorderRadius.circular(context.px(15));
    final title = '${dayLabel(placement.day, today)} ${placement.part.phrase.replaceFirst('en la ', 'por la ')}';
    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: best
            ? [BoxShadow(color: AppColors.leaf.withValues(alpha: .40), blurRadius: context.px(24), spreadRadius: -context.px(12), offset: Offset(0, context.px(10)))]
            : MoodySurface.shadow(context),
      ),
      child: Material(
        color: best ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .13), base) : base,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected ? BorderSide(color: green, width: 2) : (best ? BorderSide(color: green, width: 1.5) : BorderSide.none),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            Haptics.selection();
            onTap();
          },
          child: Padding(
            padding: context.pad(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(12.5)),
                      ),
                    ),
                    SizedBox(width: context.px(6)),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: context.pad(7, 2, 7, 2),
                          decoration: BoxDecoration(color: best ? green : MoodySurface.raised(context), borderRadius: BorderRadius.circular(99)),
                          child: Text(
                            '$tag · ${placement.pillars.label}',
                            key: ValueKey('placement-score-${placement.gap.start.toIso8601String()}'),
                            style: AppText.caption.copyWith(color: best ? Colors.white : moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.px(2)),
                Text.rich(
                  boldSpan(_capitalize(placement.position.replaceFirst('con la jornada libre', 'jornada libre')), AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10.5)), color: moody.textPrimary),
                ),
                Text(
                  'Libre de ${TimeFormat.clock(placement.gap.start)} a ${TimeFormat.clock(placement.gap.end)}',
                  style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10.5)),
                ),
                if (best)
                  Padding(
                    padding: EdgeInsets.only(top: context.px(4)),
                    child: Row(
                      children: [
                        Icon(Icons.eco_rounded, size: context.px(10), color: green),
                        SizedBox(width: context.px(3)),
                        Expanded(
                          child: Text(
                            'Te recomiendo esta',
                            style: AppText.caption.copyWith(color: green, fontWeight: FontWeight.w800, fontSize: context.px(10)),
                          ),
                        ),
                        GestureDetector(
                          key: const ValueKey('placement-why-link'),
                          onTap: onWhy,
                          child: Text(
                            'Ver por qué',
                            style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10), decoration: TextDecoration.underline),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (selected && onChoose != null)
                  Padding(
                    padding: EdgeInsets.only(top: context.px(6)),
                    child: MoodyButton(key: const ValueKey('placement-choose'), label: 'Elegir y poner la hora', onPressed: onChoose),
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
Future<void> showWhy(BuildContext context, {required List<Placement> options, required int selected, required int best, required DateTime today, bool check = false}) => openMoodySession<void>(context, (_) => _WhySheet(options: options, initial: selected, best: best, today: today, check: check));

/// CD1 y CD2: una sesión morada, con Moody explicando. Arriba, la nota de cada
/// opción (la recomendada marcada); debajo, la suma de la elegida pilar por
/// pilar. Si no es la recomendada, a la derecha va cuánto le falta en cada
/// pilar. Lo que da igual en todas va en gris.
class _WhySheet extends StatefulWidget {
  const _WhySheet({required this.options, required this.initial, required this.best, required this.today, this.check = false});

  /// La persona puso la hora y es la mejor del día.
  final bool check;
  final List<Placement> options;
  final int initial;
  final int best;
  final DateTime today;

  @override
  State<_WhySheet> createState() => _WhySheetState();
}

class _WhySheetState extends State<_WhySheet> {
  late int _selected = widget.initial;

  String _place(Placement option) => '${widget.check && identical(option, widget.options[widget.best]) ? 'Tu hora · ' : ''}${PlacementCard.dayLabel(option.day, widget.today)} ${option.part.phrase.replaceFirst('en la ', 'por la ')}';

  /// Por qué ninguna otra hora de ese día es mejor.
  String _noneBetter() {
    final mine = widget.options[widget.best];
    final others = [for (final (i, o) in widget.options.indexed) if (i != widget.best) o];
    if (others.isEmpty) return 'Ese día no hay otro hueco libre donde quepa, así que tu hora es la mejor.';
    final next = others.reduce((a, b) => a.score >= b.score ? a : b);
    final at = 'la de las ${TimeFormat.clock(next.gap.start)}';
    if (next.score >= mine.score) return 'Comparé los demás huecos libres de ese día. Ninguno la supera: el más parecido es $at, con la misma nota (${next.pillars.label}).';
    var lost = mine.pillars.pillars.first;
    var gap = 0.0;
    for (final p in mine.pillars.pillars) {
      final difference = p.points - next.pillars.pillar(p.number).points;
      if (difference > gap) {
        gap = difference;
        lost = p;
      }
    }
    final why = gap == 0 ? '' : ' Pierde sobre todo en **${lost.name.toLowerCase()}**: ${next.pillars.pillar(lost.number).reason}.';
    return 'Comparé los demás huecos libres de ese día y ninguno llega a tu **${mine.pillars.label}**. El que más se acerca es $at, con **${next.pillars.label}**.$why';
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final chosen = widget.options[_selected];
    final best = widget.options[widget.best];
    final compare = _selected != widget.best;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    // Los pilares que dan lo mismo en todas las opciones no deciden.
    bool same(int number) => widget.options.every((o) => o.pillars.pillar(number).points == chosen.pillars.pillar(number).points);
    // Con qué se compara: la recomendada o, si es esta, la que le sigue.
    final rest = [for (final (i, o) in widget.options.indexed) if (i != widget.best) o]..sort((a, b) => b.score.compareTo(a.score));
    final reference = compare ? best : rest.firstOrNull;
    String? otherLine(PillarPoints p) {
      if (reference == null) return null;
      final reason = reference.pillars.pillar(p.number).reason;
      // En la recomendada, solo la energía: es la que más pesa.
      if (reason == p.reason || (!compare && p.number != 5)) return null;
      return '${compare ? 'La recomendada' : _place(reference).replaceFirst('Tu hora · ', '')}: ${reason[0].toLowerCase()}${reason.substring(1)}';
    }

    return SessionScaffold(
      key: const ValueKey('why-sheet'),
      eyebrow: PlacementCard.dayLabel(best.day, widget.today),
      message: compare ? 'Por qué quedó debajo' : widget.check ? 'Por qué tu hora es la mejor' : 'Por qué te recomiendo ${best.part.phrase.replaceFirst('en la ', 'la ')}',
      orb: OrbMood.learn,
      tone: StageTone.purple,
      band: .30,
      confirmClose: false,
      actions: [MoodyButton.secondary(key: const ValueKey('why-back'), label: 'Volver a las opciones', onPressed: () => Navigator.of(context).maybePop())],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.check)
            Container(
              key: const ValueKey('why-none-better'),
              margin: EdgeInsets.only(bottom: context.px(8)),
              padding: context.pad(12, 10, 12, 10),
              decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(14)), boxShadow: MoodySurface.shadow(context)),
              child: Text.rich(boldSpan(_noneBetter(), AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11), height: 1.4), color: moody.textPrimary)),
            ),
          // `.score`: la nota de cada opción.
          for (final (i, option) in widget.options.indexed)
            Padding(
              padding: EdgeInsets.only(bottom: context.px(4)),
              child: Material(
                color: i == _selected ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .12), MoodySurface.card(context)) : MoodySurface.card(context),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.px(12)),
                  side: i == _selected ? BorderSide(color: green, width: 2) : BorderSide.none,
                ),
                child: InkWell(
                  key: ValueKey('why-option-$i'),
                  borderRadius: BorderRadius.circular(context.px(12)),
                  onTap: () => setState(() => _selected = i),
                  child: Padding(
                    padding: context.pad(11, 8, 11, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(_place(option), style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5))),
                        ),
                        if (i == widget.best)
                          Container(
                            margin: EdgeInsets.only(right: context.px(6)),
                            padding: context.pad(6, 1, 6, 1),
                            decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(99)),
                            child: Text('Recomendada', style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: context.px(8.5))),
                          ),
                        Text(option.pillars.label, style: AppText.headline.copyWith(color: i == _selected ? green : moody.textPrimary, fontSize: context.px(15))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          SizedBox(height: context.px(8)),
          if (compare)
            Align(
              alignment: Alignment.centerRight,
              child: Text('Puntos · frente a la recomendada', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9))),
            ),
          // `.sum`: la suma pilar por pilar.
          pillarRow(context, '1', 'Disponibilidad', 'Cabe: libre de ${TimeFormat.clock(chosen.gap.start)} a ${TimeFormat.clock(chosen.gap.end)}', 'Sí', compare ? '—' : null, false),
          for (final p in chosen.pillars.pillars)
            pillarRow(context, '${p.number}', p.name, p.reason, formatScore(p.points), compare ? scoreDelta(p.points - best.pillars.pillar(p.number).points) : null, same(p.number), other: otherLine(p)),
          pillarRow(context, '', 'Total', '', chosen.pillars.label, compare ? scoreDelta(chosen.score - best.score) : null, false, bold: true),
          SizedBox(height: context.px(6)),
          Text(
            'Cada pilar da puntos fijos según una tabla y la suma va de 0 a 10. Lo que da lo mismo en todas las opciones va en gris: no decide.',
            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9)),
          ),
        ],
      ),
    );
  }
}

/// «+1,2», «−0,4» o «0».
String scoreDelta(double value) => value.abs() < .05 ? '0' : '${value > 0 ? '+' : '−'}${formatScore(value.abs())}';

/// Un pilar: su número, la razón y sus puntos.
Widget pillarRow(BuildContext context, String n, String name, String reason, String points, String? delta, bool same, {bool bold = false, String? other}) {
  final moody = context.moody;
  final color = same ? moody.textMuted : moody.textPrimary;
  return Container(
    key: n.isEmpty ? const ValueKey('why-total') : ValueKey('why-pillar-$n'),
    padding: context.pad(2, 3, 2, 3),
    decoration: BoxDecoration(border: bold ? null : Border(bottom: BorderSide(color: moody.textPrimary.withValues(alpha: .08)))),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: context.px(16),
          child: Text(n, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(10))),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(reason.isEmpty ? name : reason, style: AppText.body.copyWith(color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: context.px(bold ? 11 : 10))),
              if (other != null) Text(other, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5))),
              if (same) Text('Igual en todas: no decide', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9))),
            ],
          ),
        ),
        SizedBox(
          width: context.px(30),
          child: Text(points, textAlign: TextAlign.right, style: AppText.pill.copyWith(color: color, fontSize: context.px(bold ? 11 : 10))),
        ),
        if (delta != null)
          SizedBox(
            width: context.px(36),
            child: Text(delta, textAlign: TextAlign.right, style: AppText.pill.copyWith(color: delta.startsWith('−') ? const Color(0xFFFF8A1F) : moody.textMuted, fontSize: context.px(10))),
          ),
      ],
    ),
  );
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
                Expanded(
                  child: Text(step, style: AppText.body.copyWith(color: moody.textPrimary)),
                ),
              ],
            ),
          ),
        // CD3 lleva a «¿Cómo funciona Moody?», en la sección de este paso.
        MoodyButton.link(
          key: const ValueKey('how-more'),
          label: 'Ver más en ¿Cómo funciona Moody?',
          onPressed: () {
            Navigator.of(context).pop();
            openHowSection(context, reschedule ? 'reprogramar' : 'planificar');
          },
        ),
      ],
    );
  },
);
