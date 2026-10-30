// Exporta el escenario de la semana (2–8 nov 2026) con la forma exacta de
// los documentos de Firestore que usa la app.
//
//   dart run tool/export_week_scenario.dart [salida.json]
//
// Por defecto escribe build/seed/week_scenario.json (no versionado).
import 'dart:convert';
import 'dart:io';

import 'package:moodydo/demo/week_scenario.dart';

void main(List<String> args) {
  final out = File(args.isEmpty ? 'build/seed/week_scenario.json' : args.first);
  final ms = WeekScenario.seededAt.millisecondsSinceEpoch;
  final payload = {
    'scenario': 'semana-2026-11-02',
    'idPrefix': WeekScenario.idPrefix,
    'updatedAtMs': ms,
    'profile': WeekScenario.profile().toJson(),
    'tasks': [
      for (final task in WeekScenario.all()) {'id': task.id, 'data': task.toJson()},
    ],
    'dailyLogs': [for (final log in WeekScenario.dailyLogs()) log.toJson()],
  };
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(payload));
  stdout.writeln(
    'Escenario exportado a ${out.path}: ${WeekScenario.all().length} tareas/eventos, '
    '${WeekScenario.dailyLogs().length} registros diarios.',
  );
}
