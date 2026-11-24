// Qué hace: 2 · Los campos y sus ventanas: fecha, hora, duración y satisfacción;
//   reglas para pasar valores entre tareas.
// Usado por: comun/componentes/sesion_con_moody.dart,
//   pantallas/agenda/componentes/datos_de_actividad.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/calendario.dart, comun/componentes/hojas_y_ventanas.dart,
//   comun/diseno/escala.dart, comun/diseno/tema.dart, modelos/actividad.dart
import '../../../comun/componentes/calendario.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import 'package:flutter/material.dart';

import '../../../modelos/actividad.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';

/// Campos editables de una tarea o evento.
enum TaskField { category, date, time, endTime, allDay, duration, priority, energy, satisfaction, flexibility, deadline }

/// Grupos de controles que se despliegan al tocar su icono.
enum FieldGroup { category, time, energy, priority, satisfaction }

/// Satisfacción esperada: guarda la escala 1–5 del puntaje y el ánimo que ajusta
/// el costo de energía.
enum SatisfactionLevel {
  enjoy('Me entusiasma', 5, Mood.happy, Icons.sentiment_very_satisfied_rounded, AppColors.leaf),
  neutral('Me da igual', 3, Mood.neutral, Icons.sentiment_neutral_rounded, AppColors.electricBlue),
  hard('Me cuesta', 1, Mood.tired, Icons.sick_rounded, AppColors.flame);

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

/// Elegir un día en una hoja desde abajo.
Future<PickResult<DateTime>?> showDateDialog(BuildContext context, {required DateTime initial, required DateTime first}) {
  var selected = initial.isBefore(first) ? first : initial;
  return showMoodySheet<PickResult<DateTime>>(
    context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: context.pad(14, 2, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '¿Qué día?',
                textAlign: TextAlign.center,
                style: AppText.headline.copyWith(color: context.moody.textPrimary, fontSize: context.px(16)),
              ),
              SizedBox(height: context.px(6)),
              MoodyCalendar(selected: selected, today: TaskLabels.clock(), first: first, onPick: (day) => setState(() => selected = day)),
              SizedBox(height: context.px(10)),
              MoodyButton(
                key: const ValueKey('date-apply'),
                label: 'Elegir ${TaskLabels.day(selected).toLowerCase()}',
                onPressed: () => Navigator.pop(context, PickResult.value(DateTime(selected.year, selected.month, selected.day))),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
