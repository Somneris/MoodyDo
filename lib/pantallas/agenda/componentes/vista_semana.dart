// Qué hace: 7 · La semana (AG2).
// Usado por: pantallas/agenda/pantallas/pantalla_agenda.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   pantallas/agenda/componentes/tarjeta_de_agenda.dart
import 'tarjeta_de_agenda.dart';
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

/// La semana: una fila por día con sus actividades; hoy resaltado.
class WeekView extends StatelessWidget {
  const WeekView({super.key, 
    required this.today,
    required this.start,
    required this.itemsFor,
    required this.onOpenDay,
    required this.onOpenItem,
    required this.onToggle,
  });

  final ValueChanged<AgendaItem> onOpenItem;

  /// Marca (o desmarca) una tarea desde su bolita.
  final ValueChanged<String> onToggle;

  final DateTime today;
  final DateTime start;
  final List<AgendaItem> Function(DateTime day) itemsFor;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return ListView(
      padding: EdgeInsets.fromLTRB(context.px(11), context.px(2), context.px(11), context.px(44) + MediaQuery.paddingOf(context).bottom),
      children: [
        for (var i = 0; i < 7; i++) _dayRow(context, moody, DateTime(start.year, start.month, start.day + i)),
      ],
    );
  }

  /// `.wd`: el día a la izquierda y sus actividades; hoy resaltado y lo
  /// pasado tenue.
  Widget _dayRow(BuildContext context, MoodyColors moody, DateTime day) {
    // Las rutinas van en el mes y en el día; en la semana, no (AG2).
    final items = itemsFor(day).where((item) => item.kind != AgendaKind.routine).toList();
    final isToday = day == today;
    final past = day.isBefore(today);
    return Padding(
      padding: EdgeInsets.only(bottom: context.px(3)),
      child: DecoratedBox(
          decoration: BoxDecoration(
            color: isToday ? MoodySurface.card(context) : null,
            borderRadius: BorderRadius.circular(context.px(12)),
            boxShadow: isToday ? MoodySurface.shadow(context) : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('week-day-${day.month}-${day.day}'),
              borderRadius: BorderRadius.circular(context.px(12)),
              onTap: () => onOpenDay(day),
              child: Padding(
                padding: context.pad(4, 5, 4, 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: context.px(34),
                      child: Opacity(opacity: past ? .55 : 1, child: Column(
                        children: [
                          Text(
                            TaskLabels.weekdaysShort[day.weekday - 1].toUpperCase(),
                            style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                          ),
                          Text(
                            '${day.day}',
                            style: AppText.headline.copyWith(color: isToday ? AppColors.leafDeep : moody.textPrimary, fontSize: context.px(14), fontWeight: FontWeight.w700, height: 1.1),
                          ),
                        ],
                      )),
                    ),
                    SizedBox(width: context.px(8)),
                    Expanded(
                      child: items.isEmpty
                          ? Text('Libre', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10)))
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, item) in items.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : context.px(3)), child: Opacity(opacity: past && !item.late ? .55 : 1, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onOpenItem(item), child: _WeekItem(item: item, onToggle: onToggle)))),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ),
    );
  }
}

/// `.it`: la raya de su categoría, la hora (sobre naranja si está atrasada), el icono de su
/// tipo (calendario o ✓), el título y, en las tareas, la bolita para marcarla.
class _WeekItem extends StatelessWidget {
  const _WeekItem({required this.item, required this.onToggle});

  final AgendaItem item;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final event = item.kind == AgendaKind.event;
    final id = item.id;
    final style = AppText.caption.copyWith(
      color: moody.textPrimary,
      fontWeight: FontWeight.w700,
      fontSize: context.px(10),
      decoration: item.done ? TextDecoration.lineThrough : null,
    );
    return AgendaCard(
      key: id == null ? null : ValueKey('week-item-$id'),
      item: item,
      radius: context.px(6),
      bar: context.px(2.5),
      padding: EdgeInsets.fromLTRB(context.px(8), context.px(3), context.px(event ? 7 : 0), context.px(3)),
      child: Row(
        children: [
          if (item.late) ...[
            LateTag(text: item.start == null ? '' : shortClock(item.start!), style: style, mark: true),
            SizedBox(width: context.px(5)),
          ] else if (item.start != null) ...[
            Text(shortClock(item.start!), style: style.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            SizedBox(width: context.px(5)),
          ],
          Icon(
            event ? Icons.calendar_today_rounded : Icons.check_rounded,
            size: context.px(event ? 9.5 : 11),
            color: agendaColor(context, item),
            semanticLabel: event ? 'Evento' : 'Tarea',
          ),
          SizedBox(width: context.px(4)),
          Expanded(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          if (!event)
            InkResponse(
              key: id == null ? null : ValueKey('week-check-$id'),
              radius: context.px(13),
              onTap: id == null ? null : () => onToggle(id),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(8)),
                child: AgendaMark(item: item, size: context.px(13)),
              ),
            ),
        ],
      ),
    );
  }
}
