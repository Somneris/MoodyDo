// Qué hace: Los módulos de Progreso (PM1–PM9) con datos reales: horarios tuyos
//   frente a los de Moody, franjas, prioridades, lo que se mueve, varias a la vez,
//   sueño, marcar a tiempo, duraciones y registro.
// Usado por: estado/controlador_de_la_app.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: modelos/actividad.dart, modelos/perfil.dart
// Notas: Dart puro. Calla sin muestra suficiente (PR3: 7 días y 10 actividades).
import '../modelos/actividad.dart';
import '../modelos/perfil.dart';

/// Lo que puede hacer la persona desde un módulo («Ver qué hacer» o una
/// acción directa).
enum ModuleAction { none, seeWhatToDo, changePeriods, reviewSleep, seeActivities }

/// Un par de cifras para comparar («Los que eliges tú · 12 de 13»).
class ModulePair {
  const ModulePair(this.leftLabel, this.left, this.rightLabel, this.right, {this.leftGood = true, this.rightGood = true});

  final String leftLabel;
  final String left;
  final String rightLabel;
  final String right;
  final bool leftGood;
  final bool rightGood;
}

/// Una página «Ver qué hacer» (RE1–RE6): el título, el dato y las salidas.
class ModuleAdvice {
  const ModuleAdvice({required this.code, required this.topic, required this.title, required this.text, required this.actions});

  final String code;

  /// De qué trata, en pequeño sobre el título.
  final String topic;
  final String title;
  final String text;

  /// Salidas, la primera es la sugerida. Las conoce la interfaz por su clave.
  final List<(String key, String label)> actions;
}

/// Un módulo de «Lo que encontré» (PM1–PM9), en su versión «va bien» o «se
/// puede mejorar». Siempre con datos reales y su tamaño de muestra.
class ProgressModule {
  const ProgressModule({
    required this.code,
    required this.good,
    required this.kicker,
    required this.title,
    this.big,
    this.text,
    this.tip,
    this.pair,
    this.bars = const [],
    this.action = ModuleAction.none,
    this.actionLabel,
    this.advice,
    this.isNew = false,
  });

  final String code;
  final bool good;

  /// «Va bien», «Mejorar», «Logro», «Ajustar» o «Registro».
  final String kicker;
  final String title;
  final String? big;
  final String? text;
  final String? tip;
  final ModulePair? pair;

  /// PM3: el orden real («1.º Estudio»).
  /// Barras (PM3): puesto, nombre y fracción del más alto.
  final List<(String, String, double)> bars;
  final ModuleAction action;
  final String? actionLabel;
  final ModuleAdvice? advice;
  final bool isNew;
}

/// Calcula los módulos de Progreso con los datos de los últimos [days] días.
/// Callan si no hay muestra suficiente: nunca inventan una conclusión.
class ProgressModules {
  const ProgressModules();

  /// Para decir algo: al menos 7 días de uso y 10 actividades resueltas.
  static const minResolved = 10;
  static const minDays = 7;

  /// Una tasa «va bien» desde aquí.
  static const goodRate = .70;

  static String _of(int a, int b) => '$a de $b';

  static bool _inWindow(Task t, DateTime from, DateTime now) {
    final at = t.scheduledStart ?? t.scheduledDate;
    return at != null && !at.isBefore(from) && !at.isAfter(now);
  }

  /// Si hay datos suficientes y, si no, cuánto falta (PR3).
  static (bool, int, int) readiness(List<Task> tasks, DateTime now, {DateTime? firstUse}) {
    final resolved = tasks.where((t) => !t.isNote && (t.isCompleted || t.resolution != null)).length;
    final start = firstUse ?? tasks.map((t) => t.createdAt).whereType<DateTime>().fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    final days = start == null ? 0 : now.difference(start).inDays + 1;
    return (resolved >= minResolved && days >= minDays, resolved, days);
  }

  /// Los cruces de los próximos 7 días: de cada par, la que se puede mover.
  static List<Task> crossings(List<Task> tasks, DateTime now) {
    final next = [
      for (final t in tasks)
        if (t.isActive && !t.isNote && !t.allDay && t.hasKnownDuration && (t.scheduledStart?.isAfter(now) ?? false) && t.scheduledStart!.isBefore(now.add(const Duration(days: 7)))) t,
    ]..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    final movable = <Task>[];
    for (var i = 0; i < next.length; i++) {
      for (var j = i + 1; j < next.length; j++) {
        if (!next[j].scheduledStart!.isBefore(next[i].scheduledEnd!)) break;
        final move = next[j].isFixed ? next[i] : next[j];
        if (!move.isFixed && !movable.contains(move)) movable.add(move);
      }
    }
    return movable;
  }

  List<ProgressModule> compute({
    required List<Task> tasks,
    required UserProfile profile,
    required DateTime now,
    int days = 7,
    int sleepPlans = 0,
    (int, int, int)? marks,
    bool markReminderOn = false,
  }) {
    final from = now.subtract(Duration(days: days));
    final window = tasks.where((t) => !t.isNote && _inWindow(t, from, now) && t.resolution != TaskResolution.cancelled).toList();
    final past = window.where((t) => t.isCompleted || t.resolution != null || (t.scheduledEnd ?? t.scheduledStart ?? now).isBefore(now)).toList();
    final modules = <ProgressModule>[];

    // PM1 · Elección de horarios: los que eliges tú frente a los míos.
    final mine = past.where((t) => !t.generatedByAlgorithm).toList();
    final moody = past.where((t) => t.generatedByAlgorithm).toList();
    if (mine.length >= 3 && moody.length >= 3) {
      final mineDone = mine.where((t) => t.isCompleted).length;
      final moodyDone = moody.where((t) => t.isCompleted).length;
      final mineOk = mineDone / mine.length >= goodRate;
      final moodyOk = moodyDone / moody.length >= goodRate;
      final pair = ModulePair('Los que eliges tú', _of(mineDone, mine.length), 'Los que te recomiendo', _of(moodyDone, moody.length), leftGood: mineOk, rightGood: moodyOk);
      final advice = ModuleAdvice(
        code: 'RE1',
        topic: 'Elección de horarios',
        title: 'Prueba mis horarios esta semana',
        text: 'Lo que te recomiendo se cumple ${_of(moodyDone, moody.length)} veces; lo que eliges tú, ${_of(mineDone, mine.length)}.',
        actions: const [('plan-pending', 'Planificar lo pendiente con Moody'), ('see-missed', 'Ver dónde fallaron'), ('ok', 'Entendido')],
      );
      modules.add(switch ((mineOk, moodyOk)) {
        (true, true) => ProgressModule(code: 'PM1a', good: true, kicker: 'Va bien', title: 'Elección de horarios', tip: 'Cumples igual de bien tus horarios y los míos. ¡Sigue así!', pair: pair),
        (true, false) => ProgressModule(code: 'PM1b', good: false, kicker: 'Mejorar', title: 'Elección de horarios', text: 'Eliges bien tus horas, pero lo que te recomiendo se queda atrás.', tip: 'Esta semana prueba a seguir mis recomendaciones.', pair: pair, action: ModuleAction.seeWhatToDo, actionLabel: 'Ver qué hacer', advice: advice),
        (false, true) => ProgressModule(code: 'PM1c', good: false, kicker: 'Mejorar', title: 'Elección de horarios', text: 'Lo que te recomiendo funciona mejor que lo que eliges.', tip: 'Déjame proponerte el horario más seguido.', pair: pair, action: ModuleAction.seeWhatToDo, actionLabel: 'Ver qué hacer', advice: advice),
        (false, false) => ProgressModule(code: 'PM1d', good: false, kicker: 'Mejorar', title: 'Elección de horarios', text: 'Se cumple poco, lo elija quien lo elija: planificas más de lo que alcanzas.', tip: 'Prueba con menos actividades por día.', pair: pair, action: ModuleAction.seeWhatToDo, actionLabel: 'Ver qué hacer', advice: advice),
      });
    }

    // PM2 · Tus franjas productivas: dónde completas de verdad.
    final completed = past.where((t) => t.isCompleted && (t.completedAt ?? t.scheduledStart) != null).toList();
    if (completed.length >= 5 && profile.productivePeriods.isNotEmpty) {
      final byPeriod = <ProductivePeriod, int>{};
      for (final t in completed) {
        final at = t.completedAt ?? t.scheduledStart!;
        byPeriod.update(ProductivePeriod.ofHour(at.hour), (v) => v + 1, ifAbsent: () => 1);
      }
      final top = byPeriod.entries.reduce((a, b) => a.value >= b.value ? a : b);
      final inDeclared = profile.productivePeriods.fold<int>(0, (sum, p) => sum + (byPeriod[p] ?? 0));
      final declared = profile.productivePeriods.map((p) => p.label.toLowerCase()).join(' y ');
      if (profile.productivePeriods.contains(top.key) || inDeclared / completed.length >= .5) {
        modules.add(ProgressModule(code: 'PM2a', good: true, kicker: 'Va bien', title: 'Tus franjas productivas', big: 'Tus franjas funcionan', text: 'Completas ${_of(inDeclared, completed.length)} ahí, como dijiste.'));
      } else {
        modules.add(ProgressModule(
          code: 'PM2b',
          good: false,
          kicker: 'Mejorar',
          title: 'Tus franjas productivas',
          big: 'Dijiste $declared',
          text: 'pero completas ${_of(top.value, completed.length)} ${top.key.label.toLowerCase()}.',
          tip: 'Quizá te conviene cambiarlas.',
          action: ModuleAction.changePeriods,
          actionLabel: 'Cambiar mis franjas',
        ));
      }
    }

    // PM3 · Tus prioridades: el orden real frente a tu orden.
    final order = [for (final c in profile.categories) if (!c.archived) c.name];
    if (order.length >= 2 && completed.length >= 5) {
      final minutes = <String, int>{};
      var withReal = 0;
      for (final t in completed) {
        final c = t.category;
        if (c == null) continue;
        final m = t.actualDurationMinutes ?? t.durationMinutes;
        if (t.actualDurationMinutes != null) withReal++;
        minutes.update(c, (v) => v + (m ?? 30), ifAbsent: () => m ?? 30);
      }
      if (minutes.isNotEmpty) {
        final real = minutes.keys.toList()..sort((a, b) => minutes[b]!.compareTo(minutes[a]!));
        final first = order.first;
        final place = real.indexOf(first);
        final top = minutes[real.first]!;
        final bars = [for (final (i, name) in real.take(3).indexed) ('${i + 1}.º', name, top == 0 ? 0.0 : minutes[name]! / top)];
        if (place == 0) {
          modules.add(ProgressModule(code: 'PM3a', good: true, kicker: 'Va bien', title: 'Tus prioridades', big: '$first va primero', text: 'como quieres.', bars: bars));
        } else {
          modules.add(ProgressModule(
            code: 'PM3b',
            good: false,
            kicker: 'Mejorar',
            title: 'Tus prioridades',
            big: place < 0 ? '$first no tuvo tiempo' : '$first quedó ${place + 1}.º',
            text: 'Es tu prioridad n.º 1, pero le dedicaste menos que a ${real.first}. (Con tiempo real en ${_of(withReal, completed.length)}.)',
            tip: 'Dale un espacio fijo a $first.',
            bars: bars,
            action: ModuleAction.seeWhatToDo,
            actionLabel: 'Ver qué hacer',
            advice: ModuleAdvice(
              code: 'RE2',
        topic: 'Tus prioridades',
              title: 'Te falta tiempo para $first',
              text: 'Es tu prioridad n.º 1 y fue la ${place < 0 ? 'última' : '${place + 1}.ª'}.',
              actions: [('plan-category:$first', 'Planificar algo de $first'), ('change-priorities', 'Cambiar mis prioridades'), ('ok', 'Entendido')],
            ),
          ));
        }
      }
    }

    // PM4 · Lo que más se mueve.
    if (past.length >= 5) {
      final moved = past.where((t) => t.rescheduleCount > 0).toList();
      if (moved.length / past.length < .2) {
        modules.add(ProgressModule(code: 'PM4a', good: true, kicker: 'Va bien', title: 'Lo que más se mueve', big: 'Casi nada', text: 'Reprogramaste solo ${_of(moved.length, past.length)}.', tip: '¡Bien planificado! Sigue así.'));
      } else {
        final byCat = <String, int>{};
        for (final t in moved) {
          byCat.update(t.category ?? 'Sin categoría', (v) => v + 1, ifAbsent: () => 1);
        }
        final top = byCat.entries.reduce((a, b) => a.value >= b.value ? a : b);
        final total = past.where((t) => (t.category ?? 'Sin categoría') == top.key).length;
        final late = moved.where((t) => (t.originalScheduledStart?.hour ?? 0) >= 20).length;
        modules.add(ProgressModule(
          code: 'PM4b',
          good: false,
          kicker: 'Mejorar',
          title: 'Lo que más se mueve',
          big: '${_of(top.value, total)} de ${top.key}',
          text: 'las reprogramaste${late * 2 >= moved.length ? '. Casi siempre estaban de noche' : ''}.',
          tip: 'Ponlas en tu franja productiva.',
          action: ModuleAction.seeWhatToDo,
          actionLabel: 'Ver qué hacer',
          advice: ModuleAdvice(
            code: 'RE3',
        topic: 'Lo que más se mueve',
            title: '${top.key} se mueve mucho',
            text: 'Reprogramaste ${_of(top.value, total)}${late > 0 ? '; $late estaban después de las 20:00' : ''}.',
            actions: [('move-category:${top.key}', 'Mover las de esta semana a tu franja'), if (late > 0) const ('change-periods', 'Planificar menos en la noche'), const ('ok', 'Entendido')],
          ),
        ));
      }
    }

    // PM5 · Varias cosas a la vez: cuando se cruzan, ¿se cumplen?
    final timed = past.where((t) => t.scheduledStart != null && t.hasKnownDuration && !t.allDay).toList();
    final together = <Task>{};
    for (var i = 0; i < timed.length; i++) {
      for (var j = i + 1; j < timed.length; j++) {
        final a = timed[i], b = timed[j];
        if (a.scheduledStart!.isBefore(b.scheduledEnd!) && b.scheduledStart!.isBefore(a.scheduledEnd!)) together.addAll([a, b]);
      }
    }
    final apart = timed.where((t) => !together.contains(t)).toList();
    if (together.length >= 3 && apart.length >= 3) {
      final tDone = together.where((t) => t.isCompleted).length;
      final aDone = apart.where((t) => t.isCompleted).length;
      final costs = tDone / together.length < aDone / apart.length - .2;
      final crossed = crossings(tasks, now);
      final pair = ModulePair('Cuando las juntaste', _of(tDone, together.length), 'Cuando no', _of(aDone, apart.length), leftGood: !costs);
      modules.add(costs
          ? ProgressModule(
              code: 'PM5a',
              good: false,
              kicker: 'Mejorar',
              title: 'Varias cosas a la vez',
              tip: 'Cuando juntas cosas, te cuesta: mejor sepáralas.',
              pair: pair,
              isNew: true,
              action: ModuleAction.seeWhatToDo,
              actionLabel: 'Ver qué hacer',
              advice: ModuleAdvice(
                code: 'RE4',
                topic: 'Varias cosas a la vez',
                title: 'Mejor sepáralas',
                text: crossed.isEmpty ? 'Cuando juntas actividades, cumples menos. Ahora no tienes cruces próximos.' : 'Tienes ${crossed.length} ${crossed.length == 1 ? 'cruce' : 'cruces'} en los próximos 7 días.',
                actions: crossed.isEmpty ? const [('ok', 'Entendido')] : const [('separate', 'Separar los cruces'), ('keep', 'Dejarlos así'), ('ok', 'Entendido')],
              ),
            )
          : ProgressModule(code: 'PM5b', good: true, kicker: 'Va bien', title: 'Varias cosas a la vez', tip: 'Juntar cosas no te afecta.', pair: pair));
    }

    // PM6 · Tu horario de sueño.
    if (sleepPlans >= 3) {
      modules.add(ProgressModule(code: 'PM6b', good: false, kicker: 'Mejorar', title: 'Tu horario de sueño', big: '$sleepPlans veces', text: 'planificaste en tu horario de sueño.', tip: '¿Cambiaron tus horas de dormir?', action: ModuleAction.reviewSleep, actionLabel: 'Revisar mi sueño'));
    } else if (past.length >= 5) {
      modules.add(ProgressModule(code: 'PM6a', good: true, kicker: 'Logro', title: 'Tu horario de sueño', big: 'Lo respetaste', tip: 'Sigue así: tu energía lo nota.'));
    }

    // PM7 · Marcar a tiempo.
    if (marks != null && marks.$3 >= 5) {
      final (onTime, forgotten, total) = marks;
      modules.add(onTime / total >= .85 || (!markReminderOn && forgotten / total < .30)
          ? ProgressModule(code: 'PM7a', good: true, kicker: 'Va bien', title: 'Marcar a tiempo', big: '${_of(onTime, total)} a tiempo', text: 'Así tus caritas y tiempos son reales.')
          : ProgressModule(
              code: 'PM7b',
              good: false,
              kicker: 'Mejorar',
              title: 'Marcar a tiempo',
              big: 'Olvidaste marcar ${_of(forgotten, total)}',
              tip: markReminderOn ? 'Te activé un recordatorio para marcar, por un tiempo.' : 'Márcalas al terminar para que aprenda bien.',
              action: ModuleAction.seeWhatToDo,
              actionLabel: 'Ver qué hacer',
              advice: markReminderOn
                  ? const ModuleAdvice(
                      code: 'RE5',
                      topic: 'Marcar a tiempo',
                      title: 'Te activé un recordatorio para marcar',
                      text: 'Te aviso 10 min después de que termine cada actividad que no hayas marcado. Se apaga solo cuando vuelves a marcar a tiempo.',
                      actions: [('ok-main', 'Entendido'), ('reminder-off', 'Apagarlo')],
                    )
                  : const ModuleAdvice(
                      code: 'RE5',
                      topic: 'Marcar a tiempo',
                      title: 'Márcalas al terminar',
                      text: 'Así tus caritas y tiempos son reales y te aconsejo mejor. Si sigues olvidando, te activo un recordatorio por un tiempo.',
                      actions: [('ok-main', 'Entendido')],
                    ),
            ));
    }

    // PM8 · Tus duraciones: solo con 5 o más tiempos reales y 20 % o más.
    final byCategory = <String, List<Task>>{};
    for (final t in completed.where((t) => t.actualDurationMinutes != null && t.hasKnownDuration && t.category != null)) {
      byCategory.putIfAbsent(t.category!, () => []).add(t);
    }
    for (final entry in byCategory.entries) {
      if (entry.value.length < 5) continue;
      final planned = entry.value.fold<int>(0, (s, t) => s + t.durationMinutes!);
      final real = entry.value.fold<int>(0, (s, t) => s + t.actualDurationMinutes!);
      final ratio = real / planned - 1;
      if (ratio.abs() < .2) continue;
      final longer = entry.value.where((t) => t.actualDurationMinutes! > t.durationMinutes!).length;
      final pct = (ratio.abs() * 100).round();
      modules.add(ProgressModule(
        code: 'PM8',
        good: false,
        kicker: 'Ajustar',
        title: 'Tus duraciones',
        big: '${entry.key} te toma un $pct % ${ratio > 0 ? 'más' : 'menos'}',
        text: 'de lo que planeas (${_of(ratio > 0 ? longer : entry.value.length - longer, entry.value.length)} veces).',
        tip: ratio > 0 ? 'Deja un margen cuando lo planifiques.' : 'Puedes planificarlo más corto.',
        action: ModuleAction.seeWhatToDo,
        actionLabel: 'Ver qué hacer',
        advice: ModuleAdvice(
          code: 'RE6',
        topic: 'Tus duraciones',
          title: '${entry.key} te toma un $pct % ${ratio > 0 ? 'más' : 'menos'} de lo que planeas',
          text: 'Pasó en ${entry.value.length} tareas con tiempo real. Es normal: casi todos subestimamos el tiempo.',
          actions: [if (ratio > 0) ('remind-duration:${entry.key}:$pct', 'Recordármelo al poner la duración'), const ('ok', 'Entendido')],
        ),
      ));
      break;
    }

    // PM9 · Tu registro.
    if (window.isNotEmpty) {
      final asPlanned = window.where((t) => t.isCompleted && t.rescheduleCount == 0).length;
      final moved = window.where((t) => t.rescheduleCount > 0).length;
      final notDone = window.where((t) => t.resolution == TaskResolution.notDone).length;
      final cancelled = tasks.where((t) => _inWindow(t, from, now) && t.resolution == TaskResolution.cancelled).length;
      modules.add(ProgressModule(
        code: 'PM9',
        good: true,
        kicker: 'Registro',
        title: days <= 7 ? 'Tu semana' : 'Tus 30 días',
        text: 'Como se planificó $asPlanned · Reprogramadas $moved · No realizadas $notDone · Canceladas $cancelled',
        action: ModuleAction.seeActivities,
        actionLabel: 'Ver las actividades',
      ));
    }
    return modules;
  }
}
