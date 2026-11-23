// Qué hace: 7 · La cuadrícula del mes (AG1).
// Usado por: pantallas/s07_agenda/agenda.dart
// Depende de: pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/barra.dart,
//   services/time_format.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../s02_escribir/barra.dart' show kFloatingBarClearance;

/// Qué se muestra en una tarjeta del mes.
enum AgendaKind { event, task }

/// Una actividad resumida para la vista mensual.
class AgendaItem {
  const AgendaItem({required this.title, required this.kind, this.start, this.done = false, this.late = false, this.id});

  final String title;
  final AgendaKind kind;

  /// Hora de inicio; `null` si no tiene.
  final DateTime? start;
  final bool done;

  /// Atrasada: se ve en ámbar.
  final bool late;
  final String? id;
}

/// El mes (AG1) en semanas continuas que se desplazan en vertical. Celdas
/// altas: en cada día se leen varias actividades con su hora de inicio, y
/// tocarlo abre su línea de tiempo.
class MonthAgenda extends StatefulWidget {
  const MonthAgenda({super.key, required this.today, required this.itemsFor, required this.onOpenDay, this.focus, this.controls});

  /// Fila de controles bajo el título (Mes/Semana, Hoy, Listas).
  final Widget? controls;

  final DateTime today;
  final List<AgendaItem> Function(DateTime day) itemsFor;
  final ValueChanged<DateTime> onOpenDay;

  /// Día que debe quedar a la vista al abrir (por defecto, el mes actual).
  final DateTime? focus;

  /// Semanas antes y después de hoy que se pueden recorrer.
  static const weeksBack = 26;
  static const weeksAhead = 78;

  @override
  State<MonthAgenda> createState() => _MonthAgendaState();
}

class _MonthAgendaState extends State<MonthAgenda> {
  ScrollController? _scroll;
  late DateTime _visibleMonth = _monthOf(widget.focus ?? widget.today);

  static DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);
  static DateTime _monthOf(DateTime value) => DateTime(value.year, value.month);

  DateTime get _firstMonday {
    final today = _day(widget.today);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return DateTime(monday.year, monday.month, monday.day - 7 * MonthAgenda.weeksBack);
  }

  DateTime _weekStart(int index) {
    final first = _firstMonday;
    return DateTime(first.year, first.month, first.day + 7 * index);
  }

  int _indexOf(DateTime day) =>
      (_day(day).difference(_firstMonday).inDays / 7).floor().clamp(0, MonthAgenda.weeksBack + MonthAgenda.weeksAhead);

  /// Semana donde empieza el mes de [day].
  int _indexOfMonth(DateTime day) => _indexOf(DateTime(day.year, day.month));

  /// Al abrir: el mes de [day] con su semana a la vista (la anterior arriba, si
  /// sigue siendo del mismo mes).
  int _openingIndex(DateTime day) {
    final week = _indexOf(day);
    return (week - 1).clamp(_indexOfMonth(day), week);
  }

  /// Dónde empieza cada semana: las semanas crecen con lo que tienen
  /// (`.mweek`, `min-height: 104px`).
  List<double> _offsets = const [];

  static const _count = MonthAgenda.weeksBack + MonthAgenda.weeksAhead + 1;

  /// El alto de cada semana: lo que necesita su día más lleno, entre 104 y
  /// 208 px del artifact.
  List<double> _extents(BuildContext context, double width) {
    final cell = (width - 2 * context.px(6)) / 7 - 2 * context.px(1);
    final scaler = MediaQuery.textScalerOf(context);
    final min = context.px(104);
    return [
      for (var index = 0; index < _count; index++)
        () {
          var tallest = 0.0;
          final start = _weekStart(index);
          for (var d = 0; d < 7; d++) {
            final day = DateTime(start.year, start.month, start.day + d);
            final items = widget.itemsFor(day);
            if (items.isEmpty) continue;
            tallest = math.max(tallest, _DayCell.needed(context, day, items, cell, scaler));
          }
          return (tallest + 2 * context.px(3) + 1).clamp(min, 2 * min);
        }(),
    ];
  }

  int _indexAt(double offset) {
    var low = 0;
    var high = _offsets.length - 2;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (_offsets[mid] <= offset) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  void _ensureController(List<double> extents) {
    final offsets = <double>[0];
    for (final e in extents) {
      offsets.add(offsets.last + e);
    }
    _offsets = offsets;
    if (_scroll != null) return;
    _scroll = ScrollController(initialScrollOffset: _offsets[_openingIndex(widget.focus ?? widget.today)])..addListener(_onScroll);
  }

  void _onScroll() {
    final controller = _scroll;
    if (controller == null || _offsets.isEmpty) return;
    // El mes del jueves de la primera semana visible (casi toda la semana).
    final index = _indexAt(controller.offset + context.px(104) * .35);
    final thursday = _weekStart(index).add(const Duration(days: 3));
    final month = _monthOf(thursday);
    if (month != _visibleMonth) setState(() => _visibleMonth = month);
  }

  void _goToday() {
    final controller = _scroll;
    if (controller == null || !controller.hasClients || _offsets.isEmpty) return;
    controller.animateTo(
      _offsets[_openingIndex(widget.today)],
      duration: AppMotion.duration(context, const Duration(milliseconds: 420)),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final name = TaskLabels.months[_visibleMonth.month - 1];
    final showToday = _monthOf(widget.today) != _visibleMonth;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                  layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                  child: Column(
                    key: ValueKey('month-title-${_visibleMonth.year}-${_visibleMonth.month}'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${name[0].toUpperCase()}${name.substring(1)}', style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(19), fontWeight: FontWeight.w800)),
                      Text('${_visibleMonth.year}', style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .82))),
                    ],
                  ),
                ),
              ),
              if (showToday)
                TextButton(
                  key: const ValueKey('calendar-today'),
                  onPressed: _goToday,
                  child: Text('Este mes', style: AppText.pill.copyWith(color: Colors.white)),
                ),
            ],
          ),
        ),
        ?widget.controls,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: context.px(6)),
          child: Row(
            children: [
              for (final letter in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
                Expanded(
                  child: Text(
                    letter,
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: context.px(3)),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final extents = _extents(context, constraints.maxWidth);
              _ensureController(extents);
              return ListView.builder(
                key: const ValueKey('month-agenda'),
                controller: _scroll,
                itemExtentBuilder: (index, _) => index < extents.length ? extents[index] : null,
                padding: EdgeInsets.fromLTRB(context.px(6), 0, context.px(6), kFloatingBarClearance),
                itemCount: _count,
                itemBuilder: (context, index) => _WeekRow(
                  start: _weekStart(index),
                  today: _day(widget.today),
                  itemsFor: widget.itemsFor,
                  onOpenDay: widget.onOpenDay,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.start, required this.today, required this.itemsFor, required this.onOpenDay});

  final DateTime start;
  final DateTime today;
  final List<AgendaItem> Function(DateTime day) itemsFor;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      // `.mweek`: solo una línea arriba; los días no se separan.
      decoration: BoxDecoration(border: Border(top: BorderSide(color: moody.stroke))),
      padding: EdgeInsets.symmetric(vertical: context.px(3)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(1)),
                child: _DayCell(
                  day: DateTime(start.year, start.month, start.day + i),
                  today: today,
                  items: itemsFor(DateTime(start.year, start.month, start.day + i)),
                  onTap: onOpenDay,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Un día (`.mday`): el número (en verde si es hoy) y sus actividades, cada
/// una con la hora pequeña arriba y el título en varias líneas.
class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.today, required this.items, required this.onTap});

  final DateTime day;
  final DateTime today;
  final List<AgendaItem> items;
  final ValueChanged<DateTime> onTap;

  /// Líneas del título como máximo (`-webkit-line-clamp: 4`).
  static const maxLines = 4;

  /// El alto que necesita el día para mostrar todo.
  static double needed(BuildContext context, DateTime day, List<AgendaItem> items, double width, TextScaler scaler) {
    final gap = context.px(2);
    var height = context.px(15) + gap + (day.day == 1 ? context.px(8) : 0);
    for (final item in items) {
      height += _Card.heightFor(context, item, width, scaler) + gap;
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final isToday = day == today;
    final past = day.isBefore(today);
    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      button: true,
      label: '${day.day} de ${TaskLabels.months[day.month - 1]}, ${items.length} actividades',
      child: InkWell(
        key: ValueKey('month-day-$key'),
        borderRadius: BorderRadius.circular(6),
        onTap: () => onTap(day),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final gap = context.px(2);
            final number = context.px(15);
            final monthLabel = day.day == 1 ? context.px(8) : 0.0;
            final more = context.px(11);
            final room = constraints.maxHeight - number - gap - monthLabel;
            // Cuántas tarjetas caben; si no caben todas, se deja sitio para «+N».
            final heights = [for (final item in items) _Card.heightFor(context, item, width, scaler) + gap];
            var fit = 0;
            var used = 0.0;
            for (final h in heights) {
              if (used + h > room) break;
              used += h;
              fit++;
            }
            if (fit < items.length) {
              while (fit > 0 && used + more > room) {
                fit--;
                used -= heights[fit];
              }
            }
            final hidden = items.length - fit;
            return ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        height: number,
                        constraints: BoxConstraints(minWidth: context.px(19)),
                        padding: EdgeInsets.symmetric(horizontal: context.px(3)),
                        alignment: Alignment.center,
                        decoration: isToday ? BoxDecoration(borderRadius: BorderRadius.circular(99), color: AppColors.leafDeep) : null,
                        child: Text(
                          '${day.day}',
                          maxLines: 1,
                          style: AppText.body.copyWith(
                            fontSize: context.px(9.5),
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: isToday ? Colors.white : (past ? moody.textMuted : moody.textPrimary),
                          ),
                        ),
                      ),
                    ),
                    if (day.day == 1)
                      SizedBox(
                        height: monthLabel,
                        child: Text(
                          TaskLabels.months[day.month - 1].substring(0, 3),
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(color: AppColors.electricBlue, fontSize: context.px(6.6), fontWeight: FontWeight.w800, height: 1.1),
                        ),
                      ),
                    SizedBox(height: gap),
                    for (final item in items.take(fit))
                      Padding(
                        padding: EdgeInsets.only(bottom: gap),
                        child: _Card(item: item),
                      ),
                    if (hidden > 0)
                      Text(
                        '+$hidden',
                        key: ValueKey('month-more-$key'),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.2), fontWeight: FontWeight.w800, height: 1.2),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Una actividad del mes (`.mi`): fondo suave del color de su tipo con una
/// raya a la izquierda; azul los eventos, verde las tareas y ámbar lo
/// atrasado. Lo hecho queda tenue y tachado.
class _Card extends StatelessWidget {
  const _Card({required this.item});

  final AgendaItem item;

  static TextStyle _title(BuildContext context) => AppText.caption.copyWith(fontSize: context.px(7.2), fontWeight: FontWeight.w700, height: 1.18);

  static TextStyle _hour(BuildContext context) => AppText.caption.copyWith(fontSize: context.px(6.6), fontWeight: FontWeight.w800, height: 1.1);

  static EdgeInsets _padding(BuildContext context) => EdgeInsets.fromLTRB(context.px(3) + 2, context.px(2), context.px(2), context.px(2));

  /// Alto real de la tarjeta en ese ancho, para saber cuántas caben.
  static double heightFor(BuildContext context, AgendaItem item, double width, TextScaler scaler) {
    final padding = _padding(context);
    final inner = math.max(8.0, width - padding.horizontal);
    final title = TextPainter(
      text: TextSpan(text: item.title, style: _title(context)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: _DayCell.maxLines,
      ellipsis: '…',
    )..layout(maxWidth: inner);
    var height = title.height + padding.vertical;
    title.dispose();
    if (item.start != null) {
      final hour = TextPainter(
        text: TextSpan(text: shortClock(item.start!), style: _hour(context)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      height += hour.height;
      hour.dispose();
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = agendaColor(item);
    final start = item.start;
    final done = item.done ? TextDecoration.lineThrough : null;
    return Opacity(
      opacity: item.done ? 0.5 : 1,
      child: Container(
        key: item.id == null ? null : ValueKey('agenda-item-${item.id}'),
        padding: _padding(context),
        decoration: BoxDecoration(
          color: color.withValues(alpha: item.kind == AgendaKind.task && !item.late ? .12 : .14),
          borderRadius: BorderRadius.circular(context.px(3)),
          border: Border(left: BorderSide(color: color, width: 2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (start != null)
              Text(
                shortClock(start),
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                style: _hour(context).copyWith(color: moody.textPrimary.withValues(alpha: .75), decoration: done),
              ),
            Text(
              item.title,
              maxLines: _DayCell.maxLines,
              overflow: TextOverflow.ellipsis,
              style: _title(context).copyWith(color: moody.textPrimary, decoration: done),
            ),
          ],
        ),
      ),
    );
  }
}

/// El color de una actividad en el mes y la semana: azul los eventos, verde
/// las tareas y ámbar lo atrasado.
Color agendaColor(AgendaItem item) => item.late
    ? AppColors.amber
    : switch (item.kind) {
        AgendaKind.event => AppColors.electricBlue,
        AgendaKind.task => AppColors.leafDeep,
      };

/// «8:00» o «9:30p»: la hora corta del artifact, sin el cero inicial.
String shortClock(DateTime value) {
  final text = TimeFormat.clock(value);
  return text
      .replaceAll(RegExp(r'^0'), '')
      .replaceAll(' a. m.', 'a')
      .replaceAll(' p. m.', 'p')
      .replaceAll(' AM', 'a')
      .replaceAll(' PM', 'p');
}
