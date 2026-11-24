// Qué hace: 0 · El calendario del mes para elegir un día, sin salir de donde se
//   está.
// Usado por: pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, servicios/vibracion.dart
import 'package:flutter/material.dart';

import '../../servicios/vibracion.dart';
import '../diseno/escala.dart';
import '../diseno/tema.dart';
import 'botones_y_tarjetas.dart';

/// Un mes para elegir un día, con el estilo de la Agenda.
class MoodyCalendar extends StatefulWidget {
  const MoodyCalendar({super.key, required this.selected, required this.today, required this.onPick, this.first});

  final DateTime? selected;
  final DateTime today;

  /// Antes de este día no se puede elegir.
  final DateTime? first;
  final ValueChanged<DateTime> onPick;

  @override
  State<MoodyCalendar> createState() => _MoodyCalendarState();
}

class _MoodyCalendarState extends State<MoodyCalendar> {
  late DateTime _month = DateTime((widget.selected ?? widget.today).year, (widget.selected ?? widget.today).month);

  void _shift(int by) {
    Haptics.selection();
    setState(() => _month = DateTime(_month.year, _month.month + by));
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final name = TaskLabels.months[_month.month - 1];
    final blank = _month.weekday - 1;
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    final first = widget.first;
    Widget arrow(IconData icon, String tip, int by) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      onPressed: () => _shift(by),
      icon: Icon(icon, color: moody.textSecondary, size: context.px(16)),
    );
    Widget day(int number) {
      final date = DateTime(_month.year, _month.month, number);
      final on = widget.selected != null && DateUtils.isSameDay(widget.selected, date);
      final today = DateUtils.isSameDay(widget.today, date);
      final off = first != null && date.isBefore(DateTime(first.year, first.month, first.day));
      return InkResponse(
        key: ValueKey('calendar-pick-${date.month}-$number'),
        radius: context.px(14),
        onTap: off
            ? null
            : () {
                Haptics.selection();
                widget.onPick(date);
              },
        child: Center(
          child: AnimatedContainer(
            duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
            width: context.px(23),
            height: context.px(23),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? AppColors.electricBlue : null,
              border: today && !on ? Border.all(color: AppColors.leafDeep, width: 1.4) : null,
            ),
            child: Text(
              '$number',
              style: AppText.pill.copyWith(
                fontSize: context.px(10.5),
                color: on ? Colors.white : (off ? moody.textMuted.withValues(alpha: .4) : (today ? AppColors.leafDeep : moody.textPrimary)),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('moody-calendar'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            arrow(Icons.chevron_left_rounded, 'Mes anterior', -1),
            Expanded(
              child: Text(
                '${name[0].toUpperCase()}${name.substring(1)} ${_month.year}',
                textAlign: TextAlign.center,
                style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(11.5)),
              ),
            ),
            arrow(Icons.chevron_right_rounded, 'Mes siguiente', 1),
          ],
        ),
        Row(
          children: [
            for (final letter in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Text(
                  letter,
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                ),
              ),
          ],
        ),
        for (var start = 1 - blank; start <= count; start += 7)
          SizedBox(
            height: context.px(26),
            child: Row(
              children: [
                for (var i = start; i < start + 7; i++) Expanded(child: i < 1 || i > count ? const SizedBox.shrink() : day(i)),
              ],
            ),
          ),
      ],
    );
  }
}
