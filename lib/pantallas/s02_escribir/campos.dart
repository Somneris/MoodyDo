// Qué hace: 2 · Los campos y sus ventanas: fecha, hora, duración y satisfacción;
//   reglas para pasar valores entre tareas.
// Usado por: pantallas/flujos.dart, pantallas/s00_lenguaje_visual/sesion.dart,
//   pantallas/s01_reposo/reposo.dart, pantallas/s02_escribir/barra.dart,
//   pantallas/s02_escribir/variables.dart,
//   pantallas/s03_planificar/conversacion.dart, pantallas/s07_agenda/detalle.dart,
//   pantallas/s07_agenda/tarjeta_detalle.dart,
//   pantallas/s09_progreso/progreso.dart, pantallas/s10_cuenta/editores.dart,
//   pantallas/s10_cuenta/rutinas.dart
// Depende de: models/task.dart, pantallas/s00_lenguaje_visual/tema.dart,
//   services/time_format.dart
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';

/// Campos editables de una tarea o evento.
enum TaskField { category, date, time, endTime, allDay, duration, priority, energy, satisfaction, flexibility, deadline }

/// Grupos de controles que se despliegan al tocar su icono.
enum FieldGroup { category, time, energy, priority, satisfaction }

/// Satisfacción esperada: guarda la escala 1–5 del puntaje y el ánimo que ajusta
/// el costo de energía.
enum SatisfactionLevel {
  enjoy('Me entusiasma', 5, Mood.happy, Icons.sentiment_very_satisfied_rounded, AppColors.leaf),
  neutral('Me da igual', 3, Mood.neutral, Icons.sentiment_neutral_rounded, AppColors.electricBlue),
  hard('Me cuesta', 1, Mood.tired, Icons.sentiment_dissatisfied_rounded, AppColors.flame);

  const SatisfactionLevel(this.label, this.score, this.mood, this.icon, this.color);

  final String label;
  final int score;
  final Mood mood;
  final IconData icon;
  final Color color;

  static SatisfactionLevel? of(Task task) {
    final score = task.satisfaction;
    if (score != null) {
      return score >= 4
          ? enjoy
          : score == 3
          ? neutral
          : hard;
    }
    return switch (task.mood) {
      Mood.happy || Mood.fun => enjoy,
      Mood.neutral => neutral,
      Mood.tired || Mood.stressed => hard,
      null => null,
    };
  }
}

/// Demanda de energía estimada; se guarda en `Task.complexity`.
enum EnergyDemand {
  low('Poca', 1),
  medium('Media', 3),
  high('Mucha', 5);

  const EnergyDemand(this.label, this.complexity);

  final String label;
  final int complexity;

  static EnergyDemand? of(Task task) {
    final value = task.complexity;
    if (value == null) return null;
    return value <= 2
        ? low
        : value == 3
        ? medium
        : high;
  }
}

/// Copia un campo de [source] a [target], incluido el caso de "sin valor".
Task applyTaskField(Task target, Task source, TaskField field) => switch (field) {
  TaskField.category => source.category == null ? target.copyWith(clearCategory: true) : target.copyWith(category: source.category),
  TaskField.date =>
    source.scheduledDate == null
        ? target.copyWith(clearScheduledDate: true, clearScheduledHour: true, clearScheduledMinute: true)
        : target.copyWith(scheduledDate: source.scheduledDate),
  TaskField.time =>
    source.scheduledHour == null
        ? target.copyWith(clearScheduledHour: true, clearScheduledMinute: true)
        : target.copyWith(
            scheduledHour: source.scheduledHour,
            scheduledMinute: source.scheduledMinute ?? 0,
            scheduledDate: target.scheduledDate ?? source.scheduledDate,
          ),
  TaskField.duration || TaskField.endTime =>
    source.durationMinutes == null ? target.copyWith(clearDurationMinutes: true) : target.copyWith(durationMinutes: source.durationMinutes),
  TaskField.allDay =>
    source.allDay
        ? target.copyWith(allDay: true, clearScheduledHour: true, clearScheduledMinute: true, clearDurationMinutes: true)
        : target.copyWith(allDay: false),
  TaskField.priority => Task.fromJson({...target.toJson(), 'importance': source.importance}),
  TaskField.energy => Task.fromJson({...target.toJson(), 'complexity': source.complexity}),
  TaskField.satisfaction => Task.fromJson({...target.toJson(), 'satisfaction': source.satisfaction, 'mood': source.mood?.name}),
  TaskField.flexibility => target.copyWith(schedulingFlexibility: source.schedulingFlexibility),
  TaskField.deadline => source.deadline == null ? target.copyWith(clearDeadline: true) : target.copyWith(deadline: source.deadline),
};

String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Resultado de una ventana: un valor, "sin valor" o nada si se canceló.
class PickResult<T> {
  const PickResult.value(T this.value) : cleared = false;
  const PickResult.cleared() : value = null, cleared = true;

  final T? value;
  final bool cleared;

  DateTime? get date => value as DateTime?;
  TimeOfDay? get time => value as TimeOfDay?;
  int? get minutes => value as int?;
}

Widget _smallDialog(BuildContext context, {required String title, required Widget child}) {
  final moody = context.moody;
  return Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    backgroundColor: moody.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 16),
            ),
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    ),
  );
}

/// Calendario compacto con Aceptar y Cancelar.
Future<PickResult<DateTime>?> showDateDialog(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  bool allowNone = false,
  String title = 'Fecha',
}) {
  var selected = initial.isBefore(first) ? first : initial;
  return showDialog<PickResult<DateTime>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => _smallDialog(
        context,
        title: title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 300,
              child: CalendarDatePicker(
                initialDate: selected,
                firstDate: first,
                lastDate: first.add(const Duration(days: 365 * 3)),
                onDateChanged: (value) => setState(() => selected = value),
              ),
            ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 4,
              children: [
                if (allowNone)
                  TextButton(
                    key: const ValueKey('date-none'),
                    onPressed: () => Navigator.pop(context, const PickResult<DateTime>.cleared()),
                    child: const Text('Sin fecha'),
                  ),
                TextButton(key: const ValueKey('dialog-cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                FilledButton(
                  key: const ValueKey('date-apply'),
                  onPressed: () => Navigator.pop(context, PickResult.value(DateTime(selected.year, selected.month, selected.day))),
                  child: const Text('Aceptar'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Rueda de hora en una ventana pequeña.
Future<PickResult<TimeOfDay>?> showTimeDialog(
  BuildContext context, {
  required String title,
  int? hour,
  int? minute,
  bool allowNone = false,
}) => showDialog<PickResult<TimeOfDay>>(
  context: context,
  builder: (context) => _smallDialog(
    context,
    title: title,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TimeWheel(
          hour: hour,
          minute: minute,
          allowNone: allowNone,
          onChanged: (time) => Navigator.pop(context, time == null ? const PickResult<TimeOfDay>.cleared() : PickResult.value(time)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(key: const ValueKey('dialog-cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ),
      ],
    ),
  ),
);

/// Duración: «No lo sé» o definirla con la rueda.
Future<PickResult<int>?> showDurationDialog(BuildContext context, {int? minutes}) => showDialog<PickResult<int>>(
  context: context,
  builder: (context) => _smallDialog(
    context,
    title: 'Duración',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DurationWheel(
          minutes: minutes,
          onChanged: (value) => Navigator.pop(context, value == null ? const PickResult<int>.cleared() : PickResult.value(value)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(key: const ValueKey('dialog-cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ),
      ],
    ),
  ),
);

class TimeWheel extends StatefulWidget {
  const TimeWheel({super.key, required this.hour, required this.minute, required this.allowNone, required this.onChanged});

  final int? hour;
  final int? minute;
  final bool allowNone;
  final ValueChanged<TimeOfDay?> onChanged;

  @override
  State<TimeWheel> createState() => TimeWheelState();
}

class TimeWheelState extends State<TimeWheel> {
  late int _hour = widget.hour ?? 9;
  late int _minute = ((widget.minute ?? 0) ~/ 5) * 5;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 18, fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily);
    final use24 = TimeFormat.use24Hours;
    return Column(
      children: [
        SizedBox(
          height: 96,
          child: Row(
            children: [
              Expanded(
                child: use24
                    ? CupertinoPicker(
                        itemExtent: 32,
                        scrollController: FixedExtentScrollController(initialItem: _hour),
                        onSelectedItemChanged: (value) => _hour = value,
                        children: [for (var h = 0; h < 24; h++) Center(child: Text(h.toString().padLeft(2, '0'), style: style()))],
                      )
                    : CupertinoPicker(
                        key: const ValueKey('wheel-hour-12'),
                        itemExtent: 32,
                        scrollController: FixedExtentScrollController(initialItem: TimeFormat.hour12(_hour) - 1),
                        onSelectedItemChanged: (value) => _hour = TimeFormat.to24(value + 1, pm: TimeFormat.isPm(_hour)),
                        children: [for (var h = 1; h <= 12; h++) Center(child: Text('$h', style: style()))],
                      ),
              ),
              Text(':', style: style()),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 32,
                  scrollController: FixedExtentScrollController(initialItem: _minute ~/ 5),
                  onSelectedItemChanged: (value) => _minute = value * 5,
                  children: [for (var m = 0; m < 60; m += 5) Center(child: Text(m.toString().padLeft(2, '0'), style: style()))],
                ),
              ),
              if (!use24)
                Expanded(
                  child: CupertinoPicker(
                    key: const ValueKey('wheel-ampm'),
                    itemExtent: 32,
                    scrollController: FixedExtentScrollController(initialItem: TimeFormat.isPm(_hour) ? 1 : 0),
                    onSelectedItemChanged: (value) => _hour = TimeFormat.to24(TimeFormat.hour12(_hour), pm: value == 1),
                    children: [
                      Center(child: Text('a. m.', style: style())),
                      Center(child: Text('p. m.', style: style())),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            if (widget.allowNone)
              TextButton(key: const ValueKey('time-none'), onPressed: () => widget.onChanged(null), child: const Text('Sin hora')),
            FilledButton.tonal(
              key: const ValueKey('time-apply'),
              onPressed: () => widget.onChanged(TimeOfDay(hour: _hour, minute: _minute)),
              child: const Text('Usar esta hora'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Rueda de duración (horas y minutos) con entrada manual en minutos. Nunca
/// asigna una duración por sí sola: hay que confirmarla o elegir "No lo sé".
class DurationWheel extends StatefulWidget {
  const DurationWheel({super.key, required this.minutes, required this.onChanged});

  final int? minutes;
  final ValueChanged<int?> onChanged;

  @override
  State<DurationWheel> createState() => _DurationWheelState();
}

class _DurationWheelState extends State<DurationWheel> {
  late int _hours = (widget.minutes ?? 0) ~/ 60;
  late int _minutes = (((widget.minutes ?? 0) % 60) ~/ 5) * 5;
  final _manual = TextEditingController();
  bool _typing = false;
  String? _error;

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  void _apply() {
    final typed = _manual.text.trim();
    if (_typing && typed.isNotEmpty) {
      final value = int.tryParse(typed);
      if (value == null || value <= 0 || value > 24 * 60) {
        setState(() => _error = 'Escribe minutos entre 1 y 1440.');
        return;
      }
      widget.onChanged(value);
      return;
    }
    final total = _hours * 60 + _minutes;
    if (total == 0) {
      setState(() => _error = 'Elige una duración o marca «No lo sé».');
      return;
    }
    widget.onChanged(total);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    TextStyle style() => AppText.body.copyWith(color: moody.textPrimary, fontSize: 17, fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_typing)
          TextField(
            key: const ValueKey('duration-manual'),
            controller: _manual,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(isDense: true, labelText: 'Minutos'),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _apply(),
          )
        else
          SizedBox(
            height: 84,
            child: Row(
              children: [
                Expanded(
                  child: CupertinoPicker(
                    key: const ValueKey('duration-hours'),
                    itemExtent: 28,
                    scrollController: FixedExtentScrollController(initialItem: _hours.clamp(0, 12)),
                    onSelectedItemChanged: (value) => setState(() {
                      _hours = value;
                      _error = null;
                    }),
                    children: [for (var h = 0; h <= 12; h++) Center(child: Text('$h h', style: style()))],
                  ),
                ),
                Expanded(
                  child: CupertinoPicker(
                    key: const ValueKey('duration-minutes'),
                    itemExtent: 28,
                    scrollController: FixedExtentScrollController(initialItem: _minutes ~/ 5),
                    onSelectedItemChanged: (value) => setState(() {
                      _minutes = value * 5;
                      _error = null;
                    }),
                    children: [for (var m = 0; m < 60; m += 5) Center(child: Text('$m min', style: style()))],
                  ),
                ),
              ],
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: AppColors.red),
            ),
          ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          children: [
            TextButton(key: const ValueKey('duration-unknown'), onPressed: () => widget.onChanged(null), child: const Text('No lo sé')),
            TextButton(
              key: const ValueKey('duration-type'),
              onPressed: () => setState(() {
                _typing = !_typing;
                _error = null;
              }),
              child: Text(_typing ? 'Usar rueda' : 'Escribir'),
            ),
            FilledButton.tonal(key: const ValueKey('duration-apply'), onPressed: _apply, child: const Text('Listo')),
          ],
        ),
      ],
    );
  }
}
