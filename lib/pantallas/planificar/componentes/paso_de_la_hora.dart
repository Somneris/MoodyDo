// Qué hace: 3 · «¿A qué hora?» (H1) y las horas del evento (EV3): el día en una
//   franja y las ruedas.
// Usado por: pantallas/planificar/pantallas/conversacion.dart
// Depende de: algoritmo/espacios_libres.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/ruedas_de_hora.dart,
//   comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart, servicios/formato_de_hora.dart
import 'dart:math' as math;
import '../../../comun/componentes/cambio_rodante.dart' show boldSpan;
import '../../../comun/componentes/ruedas_de_hora.dart';
import 'package:flutter/material.dart';
import '../../../algoritmo/espacios_libres.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';

/// H1 · «¿A qué hora?»: el día en una franja, con lo ocupado y la actividad en
/// verde (naranja si cae sobre algo), y dos ruedas que ya vienen en la hora
/// sugerida. Se guarda con un toque.
class TimeStep extends StatefulWidget {
  const TimeStep({super.key, required this.task, required this.gap, required this.agenda, required this.wake, required this.bed, required this.onChanged});

  final Task task;
  final AvailableSlot gap;
  final List<Task> agenda;

  /// Despertar y acostarse, en minutos del día.
  final int wake;
  final int bed;

  /// La hora que marcan las ruedas; los botones de abajo la usan.
  final ValueChanged<TimeOfDay> onChanged;

  @override
  State<TimeStep> createState() => _TimeStepState();
}

class _TimeStepState extends State<TimeStep> {
  late int _hour;
  late int _minute;

  @override
  void initState() {
    super.initState();
    final start = widget.gap.start;
    final rounded = start.hour * 60 + (start.minute + 4) ~/ 5 * 5;
    _hour = (rounded ~/ 60) % 24;
    _minute = rounded % 60;
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  void _report() {
    if (mounted) widget.onChanged(TimeOfDay(hour: _hour, minute: _minute));
  }

  DateTime get _day => DateTime(widget.gap.start.year, widget.gap.start.month, widget.gap.start.day);
  DateTime get _start => _day.add(Duration(hours: _hour, minutes: _minute));
  int get _length => widget.task.durationMinutes ?? (widget.task.isEvent ? 60 : 30);
  DateTime get _end => _start.add(Duration(minutes: _length));

  /// Lo que ocupa ese día, con su inicio y fin.
  List<Task> get _busy => [
    for (final t in widget.agenda)
      if (t.isActive && !t.isNote && !t.allDay && t.scheduledStart != null && DateUtils.isSameDay(t.scheduledStart, _day)) t,
  ];

  Task? get _clash {
    for (final t in _busy) {
      if (t.scheduledStart!.isBefore(_end) && t.scheduledEnd!.isAfter(_start)) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final clash = _clash;
    final clock = TimeFormat.clock(_start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DayLane(day: _day, wake: widget.wake, bed: widget.bed, busy: _busy, gap: widget.gap, mine: (_start, _end, clock), warn: clash != null, event: widget.task.isEvent),
        const SizedBox(height: 12),
        Center(
          child: TimeWheels(
            minute: _hour * 60 + _minute,
            warn: clash != null,
            onChanged: (minute) {
              setState(() {
                _hour = minute ~/ 60;
                _minute = minute % 60;
              });
              _report();
            },
          ),
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
          child: clash == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text.rich(
                    boldSpan(
                      'Ese espacio lo ocupa **${clash.title}**, de ${TimeFormat.clock(clash.scheduledStart!)} a ${TimeFormat.clock(clash.scheduledEnd!)}.',
                      AppText.caption.copyWith(color: AppColors.amber, fontWeight: FontWeight.w700),
                      color: context.moody.textPrimary,
                    ),
                    key: const ValueKey('time-clash'),
                    textAlign: TextAlign.center,
                  ),
                ),
        ),
      ],
    );
  }
}

/// El día como una franja: de despertar a dormir, con lo ocupado en gris, el
/// hueco libre teñido y la actividad que se ubica.
class DayLane extends StatelessWidget {
  const DayLane({super.key, required this.day, required this.wake, required this.bed, required this.busy, this.gap, required this.mine, required this.warn, this.event = false});

  /// Lo que se ubica es un evento.
  final bool event;

  final DateTime day;
  final int wake;
  final int bed;
  final List<Task> busy;
  final AvailableSlot? gap;
  final (DateTime, DateTime, String) mine;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final from = wake;
    final to = bed > wake ? bed : 24 * 60;
    double at(DateTime t) => ((t.difference(day).inMinutes - from) / (to - from)).clamp(0.0, 1.0);
    final marks = {from, if (from < 11 * 60) 12 * 60, if (to > 19 * 60) 18 * 60, to};
    String label(int minutes) => TimeFormat.clock(day.add(Duration(minutes: minutes)));
    // Dos filas solo si una cosa queda encima de otra.
    final stacked = busy.any((t) => t.scheduledStart!.isBefore(mine.$2) && t.scheduledEnd!.isAfter(mine.$1));
    final mineColor = warn ? AppColors.amber : AppColors.leaf;
    return Container(
      key: const ValueKey('time-lane'),
      padding: context.pad(7, 7, 7, 7),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(13)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        children: [
          SizedBox(
            height: context.px(stacked ? 48 : 25),
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                // Si se cruza, lo propio va en una segunda fila para no taparse.
                Widget block(DateTime a, DateTime b, {required Widget child, required BoxDecoration decoration, Key? key}) {
                  final w = ((at(b) - at(a)) * width).clamp(key == null ? 6.0 : 22.0, width);
                  final second = stacked && key != null;
                  return AnimatedPositioned(
                    key: key,
                    duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                    left: (at(a) * width).clamp(0.0, width - w),
                    width: w,
                    top: context.px(second ? 26 : 2),
                    height: context.px(20),
                    child: Container(decoration: decoration, padding: EdgeInsets.symmetric(horizontal: context.px(1.5)), alignment: Alignment.center, child: child),
                  );
                }

                // Un título no cabe aquí: solo si es tarea o evento.
                Widget kind(bool event, Color color) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Icon(event ? Icons.calendar_today_rounded : Icons.check_circle_outline_rounded, size: context.px(11), color: color),
                );
                return Container(
                  decoration: BoxDecoration(color: moody.isDark ? const Color(0xFF1B2431) : MoodySurface.background(context), borderRadius: BorderRadius.circular(context.px(6))),
                  child: Stack(
                    children: [
                      // Una línea por hora; las que llevan número, más marcadas.
                      for (var h = (from / 60).ceil(); h * 60 < to; h++)
                        Positioned(
                          left: (h * 60 - from) / (to - from) * width,
                          top: 0,
                          bottom: 0,
                          child: Container(width: 1, color: moody.textPrimary.withValues(alpha: marks.contains(h * 60) ? .22 : .08)),
                        ),
                      if (gap case final gap?)
                        block(
                          gap.start,
                          gap.end,
                          decoration: BoxDecoration(color: AppColors.leaf.withValues(alpha: .08), borderRadius: BorderRadius.circular(5)),
                          child: const SizedBox.shrink(),
                        ),
                      for (final t in busy)
                        block(
                          t.scheduledStart!,
                          t.scheduledEnd!,
                          decoration: BoxDecoration(
                            color: moody.isDark ? const Color(0xFF2C3849) : moody.surfaceSunken,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: moody.stroke),
                          ),
                          child: kind(t.isEvent, moody.isDark ? const Color(0xFFDCE6F5) : moody.textSecondary),
                        ),
                      block(
                        mine.$1,
                        mine.$2,
                        key: const ValueKey('time-lane-mine'),
                        decoration: BoxDecoration(
                          color: mineColor.withValues(alpha: .24),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: mineColor, width: 1.4),
                          boxShadow: [BoxShadow(color: mineColor.withValues(alpha: .35), blurRadius: 10)],
                        ),
                        child: kind(event, warn ? (moody.isDark ? AppColors.amber : const Color(0xFFA86A00)) : (moody.isDark ? const Color(0xFF7DF0C0) : AppColors.leafDeep)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(height: context.px(3)),
          // Cada número, justo debajo de su línea.
          SizedBox(
            height: context.px(11),
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final m in marks)
                    Positioned(
                      left: ((m - from) / (to - from) * box.maxWidth - context.px(18)).clamp(0.0, math.max(0.0, box.maxWidth - context.px(36))),
                      width: context.px(36),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: m == from ? Alignment.centerLeft : (m == to ? Alignment.centerRight : Alignment.center),
                        child: Text(label(m % (24 * 60)), maxLines: 1, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(8))),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// EV3: inicio y fin con dos pares de ruedas. Al mover el inicio se conserva
/// la duración.
class EventTimesStep extends StatefulWidget {
  const EventTimesStep({super.key, required this.task, required this.onChanged});

  final Task task;

  /// Inicio (hora y minuto) y duración; «Revisar», abajo, los usa.
  final void Function(int hour, int minute, int duration) onChanged;

  @override
  State<EventTimesStep> createState() => _EventTimesState();
}

class _EventTimesState extends State<EventTimesStep> {
  late int _start = (widget.task.scheduledHour ?? 9) * 60 + (widget.task.scheduledMinute ?? 0) ~/ 5 * 5;
  late int _length = widget.task.hasKnownDuration ? widget.task.durationMinutes! : 60;

  int get _end => (_start + _length) % (24 * 60);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  void _report() {
    if (mounted) widget.onChanged(_start ~/ 60, _start % 60, _length);
  }

  Widget _pair(String title, int minutes, String key, ValueChanged<int> onChanged) => Column(
    children: [
      Text(
        title,
        style: AppText.caption.copyWith(color: context.moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10.5)),
      ),
      SizedBox(height: context.px(3)),
      TimeWheels(keyPrefix: key, minute: minutes, onChanged: onChanged),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _pair('Inicio', _start, 'event-start', (value) {
        setState(() => _start = value);
        _report();
      }),
      SizedBox(height: context.px(8)),
      _pair('Fin', _end, 'event-end', (value) {
        final length = (value - _start) % (24 * 60);
        setState(() => _length = length == 0 ? 5 : length);
        _report();
      }),
    ],
  );
}
