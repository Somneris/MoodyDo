// Qué hace: 3 · «¿A qué hora?» (H1) y las horas del evento (EV3): el día en una
//   franja y las ruedas.
// Usado por: pantallas/planificar/pantallas/conversacion.dart
// Depende de: algoritmo/espacios_libres.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart, modelos/actividad.dart,
//   servicios/formato_de_hora.dart, servicios/vibracion.dart
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import '../../../algoritmo/espacios_libres.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/vibracion.dart';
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
        DayLane(day: _day, wake: widget.wake, bed: widget.bed, busy: _busy, gap: widget.gap, mine: (_start, _end, clock), warn: clash != null),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BigWheel(
              key: const ValueKey('time-hour'),
              label: 'Hora',
              wide: !TimeFormat.use24Hours,
              items: [for (var h = 0; h < 24; h++) TimeFormat.use24Hours ? '$h' : '${TimeFormat.hour12(h)} ${h < 12 ? 'a. m.' : 'p. m.'}'],
              initial: _hour,
              warn: clash != null,
              onChanged: (i) {
                setState(() => _hour = i);
                _report();
              },
            ),
            const SizedBox(width: 8),
            BigWheel(
              key: const ValueKey('time-minute'),
              label: 'Minutos',
              items: [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')],
              initial: _minute ~/ 5,
              warn: clash != null,
              onChanged: (i) {
                setState(() => _minute = i * 5);
                _report();
              },
            ),
          ],
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
          child: clash == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Ese espacio lo ocupa «${clash.title}», de ${TimeFormat.clock(clash.scheduledStart!)} a ${TimeFormat.clock(clash.scheduledEnd!)}.',
                    key: const ValueKey('time-clash'),
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: AppColors.amber, fontWeight: FontWeight.w800),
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
  const DayLane({super.key, required this.day, required this.wake, required this.bed, required this.busy, this.gap, required this.mine, required this.warn, this.twoRows = false});

  /// Lo que había arriba y lo propio abajo (al revisar una hora).
  final bool twoRows;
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
    String label(int minutes) => TimeFormat.clock(day.add(Duration(minutes: minutes)));
    final mineColor = warn ? AppColors.amber : AppColors.leaf;
    return Container(
      key: const ValueKey('time-lane'),
      padding: context.pad(7, 7, 7, 7),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(13)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        children: [
          SizedBox(
            height: context.px(warn || twoRows ? 48 : 24),
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                // Si se cruza, lo propio va en una segunda fila para no taparse.
                Widget block(DateTime a, DateTime b, {required Widget child, required BoxDecoration decoration, Key? key}) {
                  final w = ((at(b) - at(a)) * width).clamp(key == null ? 6.0 : 40.0, width);
                  final second = (warn || twoRows) && key != null;
                  return AnimatedPositioned(
                    key: key,
                    duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                    left: (at(a) * width).clamp(0.0, width - w),
                    width: w,
                    top: context.px(second ? 26 : 2),
                    height: context.px(20),
                    child: Container(decoration: decoration, padding: EdgeInsets.symmetric(horizontal: context.px(4)), alignment: Alignment.centerLeft, child: child),
                  );
                }

                Text tiny(String text, Color color) => Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: AppText.caption.copyWith(color: color, fontSize: context.px(8.5), fontWeight: FontWeight.w800),
                );
                return Container(
                  decoration: BoxDecoration(color: MoodySurface.background(context), borderRadius: BorderRadius.circular(context.px(6))),
                  child: Stack(
                    children: [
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
                            color: moody.surfaceSunken,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: moody.stroke),
                          ),
                          child: tiny(t.title, moody.textSecondary),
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
                        child: tiny(mine.$3, warn ? AppColors.amber : AppColors.leafDeep),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(height: context.px(3)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (i, m) in [from, if (from < 12 * 60) 12 * 60, if (to > 18 * 60) 18 * 60, to].indexed) ...[
                if (i > 0) const Spacer(),
                Flexible(
                  flex: 4,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label(m % (24 * 60)), maxLines: 1, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(8))),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Una rueda grande con su nombre arriba, como la del reloj del teléfono.
class BigWheel extends StatelessWidget {
  const BigWheel({super.key, required this.label, required this.items, required this.initial, required this.onChanged, this.warn = false, this.wide = false, this.compact = false});

  final String label;
  final List<String> items;
  final int initial;
  final ValueChanged<int> onChanged;
  final bool warn;
  final bool wide;

  /// Más baja, sin nombre: para dos pares en una pantalla.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final family = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return Container(
      width: context.px(wide ? 112 : 92),
      padding: EdgeInsets.only(top: context.px(compact ? 2 : 6), bottom: context.px(compact ? 2 : 4)),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        children: [
          if (!compact)
            Text(
              label,
              style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9), fontWeight: FontWeight.w800),
            ),
          SizedBox(
            height: context.px(compact ? 66 : 80),
            child: CupertinoPicker(
              itemExtent: context.px(23),
              scrollController: FixedExtentScrollController(initialItem: initial),
              selectionOverlay: AnimatedContainer(
                duration: AppMotion.duration(context, const Duration(milliseconds: 200)),
                margin: EdgeInsets.symmetric(horizontal: context.px(7)),
                // Translúcido: la rueda dibuja la selección encima del número.
                decoration: BoxDecoration(
                  color: context.moody.textPrimary.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(context.px(10)),
                  border: warn ? Border.all(color: AppColors.amber, width: 1.5) : null,
                ),
              ),
              onSelectedItemChanged: (index) {
                Haptics.selection();
                onChanged(index);
              },
              children: [
                for (final item in items)
                  Center(
                    child: Text(
                      item,
                      style: TextStyle(fontFamily: family, color: warn ? AppColors.amber : moody.textPrimary, fontSize: context.px(wide ? 14 : 17), fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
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

  Widget _pair(String title, int minutes, String key, int version, ValueChanged<int> onChanged) {
    final moody = context.moody;
    return Column(
      children: [
        Text(
          title,
          style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10.5)),
        ),
        SizedBox(height: context.px(2)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BigWheel(
              key: ValueKey('$key-hour-$version'),
              label: 'Hora',
              compact: true,
              wide: !TimeFormat.use24Hours,
              items: [for (var h = 0; h < 24; h++) TimeFormat.use24Hours ? '$h' : '${TimeFormat.hour12(h)} ${h < 12 ? 'a. m.' : 'p. m.'}'],
              initial: minutes ~/ 60,
              onChanged: (h) => onChanged(h * 60 + minutes % 60),
            ),
            const SizedBox(width: 8),
            BigWheel(
              key: ValueKey('$key-minute-$version'),
              label: 'Minutos',
              compact: true,
              items: [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')],
              initial: minutes % 60 ~/ 5,
              onChanged: (i) => onChanged(minutes ~/ 60 * 60 + i * 5),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _pair('Inicio', _start, 'event-start', 0, (value) {
        setState(() => _start = value);
        _report();
      }),
      SizedBox(height: context.px(8)),
      _pair('Fin', _end, 'event-end', _start, (value) {
        final length = (value - _start) % (24 * 60);
        setState(() => _length = length == 0 ? 5 : length);
        _report();
      }),
    ],
  );
}
