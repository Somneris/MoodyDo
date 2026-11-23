// Qué hace: 7 · La cuadrícula del mes (AG1).
// Usado por: pantallas/s07_agenda/agenda.dart, pantallas/s07_agenda/dia.dart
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
  const AgendaItem({required this.title, required this.kind, this.start, this.done = false, this.late = false, this.category, this.id});

  final String title;
  final AgendaKind kind;

  /// Hora de inicio; `null` si no tiene.
  final DateTime? start;
  final bool done;

  /// Atrasada (desde el día siguiente): su hora va sobre naranja.
  final bool late;

  /// Da el color de la raya.
  final String? category;
  final String? id;
}

/// El mes (AG1) en semanas continuas que se desplazan en vertical. Cada
/// actividad: la hora y hasta dos líneas del título, con el color de su
/// categoría; las tareas llevan su bolita. Tocar un día abre su línea de tiempo.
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

  int _indexOf(DateTime day) => (_day(day).difference(_firstMonday).inDays / 7).floor().clamp(0, MonthAgenda.weeksBack + MonthAgenda.weeksAhead);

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
    controller.animateTo(_offsets[_openingIndex(widget.today)], duration: AppMotion.duration(context, const Duration(milliseconds: 420)), curve: Curves.easeOutCubic);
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
                      Text(
                        '${name[0].toUpperCase()}${name.substring(1)}',
                        style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(19), fontWeight: FontWeight.w800),
                      ),
                      Text('${_visibleMonth.year}', style: AppText.caption.copyWith(color: Colors.white)),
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
                    style: AppText.caption.copyWith(color: moody.isDark ? moody.textMuted : moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(8.5)),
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
                padding: EdgeInsets.fromLTRB(context.px(6), 0, context.px(6), MediaQuery.paddingOf(context).bottom),
                itemCount: _count,
                itemBuilder: (context, index) => _WeekRow(start: _weekStart(index), today: _day(widget.today), itemsFor: widget.itemsFor, onOpenDay: widget.onOpenDay),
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
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: moody.stroke)),
      ),
      padding: EdgeInsets.symmetric(vertical: context.px(3)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(1)),
                child: _DayCell(day: DateTime(start.year, start.month, start.day + i), today: today, items: itemsFor(DateTime(start.year, start.month, start.day + i)), onTap: onOpenDay),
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

  /// Líneas del título como máximo: se lee buena parte y caben varias.
  static const maxLines = 2;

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
            // Si no cabe todo, primero se ocultan las rutinas y la última línea
            // dice cuántas actividades faltan.
            double heightOf(AgendaItem item) => _Card.heightFor(context, item, width, scaler) + gap;
            var items = this.items;
            double total() => items.fold(0.0, (sum, item) => sum + heightOf(item));
            if (total() > room) {
              items = [
                for (final item in items)
                  if (item.kind != AgendaKind.routine) item,
              ];
            }
            final heights = [for (final item in items) heightOf(item)];
            var fit = 0;
            var used = 0.0;
            for (final h in heights) {
              if (used + h > room) break;
              used += h;
              fit++;
            }
            while (fit < items.length && fit > 0 && used + more > room) {
              fit--;
              used -= heights[fit];
            }
            final hidden = items.length - fit;
            return SizedBox.expand(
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
                        width: context.px(19),
                        alignment: Alignment.center,
                        decoration: isToday ? BoxDecoration(borderRadius: BorderRadius.circular(99), color: AppColors.leafDeep) : null,
                        child: Text(
                          '${day.day}',
                          maxLines: 1,
                          style: AppText.body.copyWith(fontSize: context.px(9.5), height: 1, fontWeight: FontWeight.w800, color: isToday ? Colors.white : (past ? moody.textMuted : moody.textPrimary)),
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

/// Una actividad del mes (`.mi`) con el color de su categoría. La tarea lleva
/// su bolita a la derecha y la rutina va en gris, en una línea.
class _Card extends StatelessWidget {
  const _Card({required this.item});

  final AgendaItem item;

  int get _lines => item.kind == AgendaKind.routine ? 1 : _DayCell.maxLines;

  /// La línea de arriba: la hora o, si está atrasada y no tiene, solo el «!».
  String? get _top => item.kind == AgendaKind.routine ? null : (item.start != null ? shortClock(item.start!) : (item.late ? '' : null));

  /// Sin línea de arriba, la bolita comparte la fila con el título.
  int get _inline => _top != null ? 0 : (item.kind == AgendaKind.task ? 1 : 0);

  static TextStyle _title(BuildContext context) =>
      DefaultTextStyle.of(context).style.merge(AppText.caption).copyWith(fontSize: context.px(6.2), fontWeight: FontWeight.w700, height: 1.16, letterSpacing: -.1);

  static TextStyle _hour(BuildContext context) =>
      DefaultTextStyle.of(context).style.merge(AppText.caption).copyWith(fontSize: context.px(6), fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -.1);

  static double _markSize(BuildContext context) => context.px(6.6);
  static double _bar(BuildContext context) => context.px(2);

  static EdgeInsets _padding(BuildContext context) => EdgeInsets.fromLTRB(_bar(context) + context.px(1.6), context.px(1.5), context.px(1), context.px(1.5));

  /// Medir texto cuesta; el mismo título en el mismo ancho mide siempre igual.
  static final Map<(String, AgendaKind, String?, int, double, double, double), double> _measured = {};

  /// Alto real de la tarjeta en ese ancho, para saber cuántas caben.
  static double heightFor(BuildContext context, AgendaItem item, double width, TextScaler scaler) {
    final title = _title(context);
    final card = _Card(item: item);
    final key = (item.title, item.kind, card._top, card._inline, width, title.fontSize!, scaler.scale(100));
    if (_measured.length > 4000) _measured.clear();
    return _measured.putIfAbsent(key, () {
      final padding = _padding(context);
      var inner = width - padding.horizontal;
      inner -= card._inline * (_markSize(context) + 1);
      final painter = TextPainter(
        text: TextSpan(text: item.title, style: title),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: card._lines,
        ellipsis: '…',
      )..layout(maxWidth: math.max(8.0, inner));
      var height = painter.height + padding.vertical;
      painter.dispose();
      if (card._top != null) height += math.max(scaler.scale(_hour(context).fontSize! * 1.1) + _hour(context).fontSize! * .12, _markSize(context)) + 1;
      return height;
    });
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final routine = item.kind == AgendaKind.routine;
    final done = item.done ? TextDecoration.lineThrough : null;
    final top = _top;
    final mark = item.kind == AgendaKind.task ? AgendaMark(item: item, size: _markSize(context)) : null;
    final title = Text(
      item.title,
      maxLines: _lines,
      overflow: TextOverflow.ellipsis,
      style: _title(context).copyWith(color: routine ? routineColors(context).$2 : moody.textPrimary, decoration: done),
    );
    return AgendaCard(
      item: item,
      key: item.id == null ? null : ValueKey('agenda-item-${item.id}'),
      radius: context.px(3),
      bar: _bar(context),
      padding: _padding(context),
      child: top == null
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: title),
                if (mark != null) ...[const SizedBox(width: 1), mark],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: item.late
                            ? LateTag(text: top, style: _hour(context))
                            : Text(
                                top,
                                maxLines: 1,
                                softWrap: false,
                                style: _hour(context).copyWith(color: moody.textSecondary, decoration: done),
                              ),
                      ),
                    ),
                    ?mark,
                  ],
                ),
                const SizedBox(height: 1),
                title,
              ],
            ),
    );
  }
}

/// El naranja de lo atrasado, el mismo en claro y en oscuro. Va de fondo con
/// letra blanca; es el naranja de la app, un poco más hondo para que se lea.
const lateFill = Color(0xFFEE8516);

/// Fondo y letra de las rutinas: siempre los mismos, discretos pero legibles.
(Color, Color) routineColors(BuildContext context) => context.moody.isDark ? (const Color(0xFF2B3443), const Color(0xFFD3DAE6)) : (const Color(0xFFDFE5EE), const Color(0xFF3E4A5C));

/// El color de una actividad: el de su categoría, como en el día y las listas.
Color agendaColor(BuildContext context, AgendaItem item) => item.kind == AgendaKind.routine || item.category == null ? context.moody.textMuted : TaskLabels.categoryColor(item.category);

/// La etiqueta de lo atrasado: la hora sobre naranja (sin hora, un «!»). Con
/// [mark], lleva además el «!» antes de la hora.
class LateTag extends StatelessWidget {
  const LateTag({super.key, required this.text, required this.style, this.mark = false});

  final String text;
  final TextStyle style;
  final bool mark;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Atrasada',
    child: Container(
      key: const ValueKey('agenda-late'),
      padding: EdgeInsets.symmetric(horizontal: style.fontSize! * .35, vertical: style.fontSize! * .06),
      decoration: BoxDecoration(color: lateFill, borderRadius: BorderRadius.circular(style.fontSize! * .32)),
      child: Text(
        text.isEmpty ? '!' : (mark ? '! $text' : text),
        maxLines: 1,
        softWrap: false,
        style: style.copyWith(color: Colors.white, fontWeight: FontWeight.w900, decoration: TextDecoration.none),
      ),
    ),
  );
}

/// La tarjeta del mes y de la semana: el fondo y la raya con el color de la
/// categoría.
class AgendaCard extends StatelessWidget {
  const AgendaCard({super.key, required this.item, required this.radius, required this.bar, required this.padding, required this.child});

  final AgendaItem item;
  final double radius;
  final double bar;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final routine = item.kind == AgendaKind.routine;
    final fill = routine ? routineColors(context).$1 : agendaColor(context, item).withValues(alpha: dark ? .28 : .15);
    return Opacity(
      opacity: item.done ? .5 : 1,
      child: Container(
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radius)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            children: [
              if (!routine)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: bar,
                  child: ColoredBox(key: item.id == null ? null : ValueKey('agenda-bar-${item.id}'), color: agendaColor(context, item)),
                ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// La bolita de marcar de una tarea (con ✓ si está hecha).
class AgendaMark extends StatelessWidget {
  const AgendaMark({super.key, required this.item, required this.size});

  final AgendaItem item;
  final double size;

  @override
  Widget build(BuildContext context) => Icon(
    item.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
    key: item.id == null ? null : ValueKey('agenda-mark-${item.id}'),
    size: size,
    color: agendaColor(context, item),
    semanticLabel: item.done ? 'Tarea hecha' : 'Tarea',
  );
}

/// «9:00» o «9:30 p. m.» abreviado a «9:30p» para que quepa.
String shortClock(DateTime value) => TimeFormat.clock(value).replaceAll(' a. m.', 'a').replaceAll(' p. m.', 'p');
