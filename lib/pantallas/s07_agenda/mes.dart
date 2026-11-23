// Qué hace: 7 · La cuadrícula del mes (AG1).
// Usado por: pantallas/s07_agenda/agenda.dart
// Depende de: pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/time_format.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/componentes.dart';

/// Qué se muestra en una tarjeta del mes.
enum AgendaKind { event, task, routine }

/// Una actividad resumida para la vista mensual.
class AgendaItem {
  const AgendaItem({required this.title, required this.kind, this.start, this.done = false, this.late = false, this.id});

  final String title;
  final AgendaKind kind;

  /// Hora de inicio; `null` si no tiene.
  final DateTime? start;
  final bool done;

  /// Atrasada: en la semana se ve en ámbar.
  final bool late;
  final String? id;
}

/// Mes en semanas continuas que se desplazan en vertical, como un calendario
/// de bolsillo. Cada día muestra tarjetas pequeñas (título recortado y hora) y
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
  double _extent = 0;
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

  void _ensureController(double extent) {
    if (_scroll != null && (_extent - extent).abs() < 0.5) return;
    final previous = _scroll;
    final offset = previous == null || !previous.hasClients
        ? _openingIndex(widget.focus ?? widget.today) * extent
        : previous.offset / _extent * extent;
    _extent = extent;
    _scroll = ScrollController(initialScrollOffset: offset)..addListener(_onScroll);
    if (previous != null) WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
  }

  void _onScroll() {
    final controller = _scroll;
    if (controller == null || _extent == 0) return;
    // El mes del jueves de la primera semana visible (casi toda la semana).
    final index = (controller.offset / _extent + 0.35).floor();
    final thursday = _weekStart(index).add(const Duration(days: 3));
    final month = _monthOf(thursday);
    if (month != _visibleMonth) setState(() => _visibleMonth = month);
  }

  void _goToday() {
    final controller = _scroll;
    if (controller == null || !controller.hasClients) return;
    controller.animateTo(
      _openingIndex(widget.today) * _extent,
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
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final letter in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
                Expanded(
                  child: Text(
                    letter,
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: moody.isDark ? moody.textMuted : moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(7.9)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Unas dos semanas a la vista.
              final extent = (constraints.maxHeight * 0.46).clamp(150.0, 300.0);
              _ensureController(extent);
              return ListView.builder(
                key: const ValueKey('month-agenda'),
                controller: _scroll,
                itemExtent: extent,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                itemCount: MonthAgenda.weeksBack + MonthAgenda.weeksAhead + 1,
                itemBuilder: (context, index) => _WeekRow(
                  start: _weekStart(index),
                  today: _day(widget.today),
                  height: extent,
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
  const _WeekRow({required this.start, required this.today, required this.height, required this.itemsFor, required this.onOpenDay});

  final DateTime start;
  final DateTime today;
  final double height;
  final List<AgendaItem> Function(DateTime day) itemsFor;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: moody.stroke)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              // Sin líneas verticales: solo las semanas se separan.
              child: _DayCell(
                day: DateTime(start.year, start.month, start.day + i),
                today: today,
                height: height,
                items: itemsFor(DateTime(start.year, start.month, start.day + i)),
                onTap: onOpenDay,
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.today, required this.height, required this.items, required this.onTap});

  final DateTime day;
  final DateTime today;
  final double height;
  final List<AgendaItem> items;
  final ValueChanged<DateTime> onTap;

  static const _cardGap = 2.0;

  /// Con hora: dos líneas (hora pequeña y título). Sin hora: solo el título.
  static double _cardHeight(AgendaItem item) =>
      item.start == null || item.kind == AgendaKind.routine ? 16.0 : (item.kind == AgendaKind.task ? 25.0 : 27.0);

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final isToday = day == today;
    final past = day.isBefore(today);
    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    // Cuántas tarjetas caben; si no caben todas, la última dice cuántas faltan.
    final room = height - 34;
    var used = 0.0;
    var fit = 0;
    for (final item in items) {
      final next = used + _cardHeight(item) + _cardGap;
      if (next > room) break;
      used = next;
      fit++;
    }
    final overflow = items.length - fit;
    final shown = overflow > 0 ? items.take(math.max(0, fit - 1)).toList() : items;
    final hidden = items.length - shown.length;
    return Semantics(
      button: true,
      label: '${day.day} de ${TaskLabels.months[day.month - 1]}, ${items.length} actividades',
      child: InkWell(
        key: ValueKey('month-day-$key'),
        onTap: () => onTap(day),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(1.5, 4, 1.5, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: isToday ? const BoxDecoration(shape: BoxShape.circle, color: AppColors.electricBlue) : null,
                  child: Text(
                    day.day == 1 ? '1' : '${day.day}',
                    style: AppText.body.copyWith(
                      fontSize: context.px(8.5),
                      fontWeight: isToday || day.day == 1 ? FontWeight.w800 : FontWeight.w600,
                      color: isToday ? Colors.white : (past ? moody.textMuted : moody.textPrimary),
                    ),
                  ),
                ),
              ),
              if (day.day == 1)
                Text(
                  TaskLabels.months[day.month - 1].substring(0, 3),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: AppColors.electricBlue, fontSize: context.px(6.2), fontWeight: FontWeight.w800, height: 1),
                )
              else
                const SizedBox(height: 4),
              const SizedBox(height: 2),
              for (final item in shown) _Card(item: item),
              if (hidden > 0)
                Text(
                  '+$hidden',
                  key: ValueKey('month-more-$key'),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(6.6), fontWeight: FontWeight.w800),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.item});

  final AgendaItem item;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (Color background, Color text) = switch (item.kind) {
      AgendaKind.event => (AppColors.electricBlue.withValues(alpha: 0.16), AppColors.electricBlue),
      AgendaKind.task => (AppColors.leaf.withValues(alpha: 0.18), AppColors.leafDeep),
      AgendaKind.routine => (moody.surfaceSunken, moody.textMuted),
    };
    final start = item.start;
    final twoLines = start != null && item.kind != AgendaKind.routine;
    final titleStyle = AppText.caption.copyWith(
      color: text,
      fontSize: context.px(6.2),
      fontWeight: FontWeight.w700,
      height: 1.1,
      decoration: item.done ? TextDecoration.lineThrough : null,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: _DayCell._cardGap),
      child: Opacity(
        opacity: item.done ? 0.5 : 1,
        child: Container(
          key: item.id == null ? null : ValueKey('agenda-item-${item.id}'),
          height: _DayCell._cardHeight(item),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1.5),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(4),
            border: item.kind == AgendaKind.event ? const Border(left: BorderSide(color: AppColors.electricBlue, width: 2)) : null,
          ),
          // Con texto grande se recorta en vez de desbordarse.
          child: ClipRect(
            child: OverflowBox(
              maxHeight: double.infinity,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (twoLines)
                    Text(
                      shortClock(start),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: AppText.caption.copyWith(
                        color: text.withValues(alpha: 0.75),
                        fontSize: context.px(5.3),
                        fontWeight: FontWeight.w600,
                        height: 1.05,
                      ),
                    ),
                  Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false, style: titleStyle),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// El color de una actividad en la semana: azul los eventos, verde las tareas
/// y ámbar lo atrasado.
Color agendaColor(AgendaItem item) => item.late ? AppColors.amber : (item.kind == AgendaKind.event ? AppColors.electricBlue : AppColors.leafDeep);

/// «9:00» o «9:30 p. m.» abreviado a «9:30p» para que quepa.
String shortClock(DateTime value) => TimeFormat.clock(value).replaceAll(' a. m.', 'a').replaceAll(' p. m.', 'p');
