// Cubre: el escenario de un mes y sus validaciones; genera
// test/scenarios/month_report.md.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/demostracion/escenario_de_un_mes.dart';
import 'package:moodydo/servicios/guardar_ajustes.dart';
import 'package:moodydo/servicios/guardar_registros_diarios.dart';
import 'package:moodydo/servicios/almacenamiento_en_memoria.dart';
import 'package:moodydo/servicios/guardar_actividades.dart';
import 'package:moodydo/servicios/guardar_perfil.dart';
import 'package:moodydo/estado/controlador_de_la_app.dart';

void main() {
  final today = DateTime(2026, 10, 22, 7, 30);

  Future<(AppController, ScenarioMetrics, MemoryKeyValueStorage)> run() async {
    var clock = today;
    final storage = MemoryKeyValueStorage();
    final controller = AppController(
      taskRepository: TaskRepository(storage: storage, clock: () => clock),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: DailyLogRepository(storage: storage, clock: () => clock),
      clock: () => clock,
    );
    await controller.load();
    final metrics = await MonthScenario().run(
      controller,
      today: today,
      setClock: (value) => clock = value,
    );
    return (controller, metrics, storage);
  }

  test('one month scenario respects constraints and is reproducible', () async {
    final (controller, metrics, storage) = await run();
    final tasks = controller.tasks;
    final profile = controller.profile;

    // 1 y 5. Ninguna recomendación ni replanificación deja solapamientos o
    // tareas fuera de disponibilidad/rutinas.
    expect(
      MonthScenario.overlaps(tasks).map((p) => '${p.$1.title} ${p.$1.scheduledStart} <> ${p.$2.title} ${p.$2.scheduledStart}'),
      isEmpty,
    );
    for (final task in tasks.where((t) => t.generatedByAlgorithm && t.scheduledStart != null)) {
      expect(MonthScenario.respectsProfile(task, profile), isTrue, reason: '${task.title} ${task.scheduledStart}');
    }

    // 3. Toda tarea agendada por el algoritmo tiene explicación.
    expect(
      tasks.where((t) => t.generatedByAlgorithm).every((t) => (t.aiReason ?? '').isNotEmpty),
      isTrue,
    );

    // 4. Las tareas fijas nunca se mueven sin autorización.
    expect(metrics.fixedTasksMoved, 0);
    // En el escenario todas las fijas son eventos manuales; el replanificador
    // marca lo que mueve con generatedByAlgorithm, así que ninguna debe tenerlo.
    final fixed = tasks.where((t) => t.isFixed).toList();
    expect(fixed, isNotEmpty);
    expect(fixed.where((t) => t.generatedByAlgorithm), isEmpty);

    // 6. El feedback se registra sin duplicados.
    final ids = profile.history.processedFeedbackIds;
    expect(ids.toSet().length, ids.length);
    final behavior = profile.history.completionBehavior!;
    expect(behavior.completedTaskCount, metrics.completed);
    expect(behavior.incompleteTaskCount, metrics.postponed + metrics.interrupted);

    // Hay días sin espacio viable y conflictos deliberados.
    expect(metrics.noViableSlot, greaterThan(0));
    expect(metrics.conflictsDetected, greaterThan(0));
    expect(metrics.userProposalsEvaluated, greaterThan(0));

    // El historial aprendido refleja la preferencia oculta: Estudio rinde
    // mejor en la mañana que en la tarde.
    final study = profile.history.taskTimeCompatibility.where((c) => c.taskCategory == 'Estudio');
    final morning = study.where((c) => c.hourOfDay < 12 && c.sampleCount >= 2);
    final late = study.where((c) => c.hourOfDay >= 16 && c.sampleCount >= 2);
    if (morning.isNotEmpty && late.isNotEmpty) {
      double mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
      expect(mean(morning.map((c) => c.compatibility)), greaterThan(mean(late.map((c) => c.compatibility))));
    }
    final studyDuration = profile.history.durationHistory.where((d) => d.taskCategory == 'Estudio');
    if (studyDuration.isNotEmpty) {
      expect(studyDuration.single.averageActualMinutes,
          greaterThan(studyDuration.single.averageEstimatedMinutes));
    }

    // 8. Los datos persisten al recrear el controlador.
    final restarted = AppController(
      taskRepository: TaskRepository(storage: storage),
      profileRepository: UserProfileRepository(storage: storage),
      settingsRepository: AppSettingsRepository(storage: storage),
      dailyLogRepository: DailyLogRepository(storage: storage, clock: () => today),
      clock: () => today,
    );
    await restarted.load();
    expect(restarted.tasks.where((task) => task.routineId == null).length, tasks.length, reason: 'sin contar las repeticiones de las rutinas');
    expect(restarted.profile.history.processedFeedbackIds, ids);

    // 7. Repetir el escenario produce exactamente el mismo resultado.
    final (again, againMetrics, _) = await run();
    expect(againMetrics.toMap(), metrics.toMap());
    expect(
      again.tasks.map((t) => '${t.title}|${t.scheduledStart}|${t.isCompleted}').toList(),
      tasks.map((t) => '${t.title}|${t.scheduledStart}|${t.isCompleted}').toList(),
    );

    final report = StringBuffer()
      ..writeln('# Escenario sintético de un mes (semilla 2026)')
      ..writeln()
      ..writeln('Métricas SINTÉTICAS generadas por `test/month_scenario_test.dart`; no representan uso real.')
      ..writeln()
      ..writeln('| Métrica | Valor |')
      ..writeln('| --- | ---: |');
    metrics.toMap().forEach((key, value) => report.writeln('| $key | $value |'));
    File('test/scenarios/month_report.md')
      ..createSync(recursive: true)
      ..writeAsStringSync(report.toString());
    // ignore: avoid_print
    print(metrics.toMap());
  });
}
