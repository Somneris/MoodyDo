// Qué hace: exporta el escenario de la semana (9 a 15 nov 2026) con la forma exacta
//   de los documentos de Firestore, para que lo cargue seed_test_account.mjs.
// Uso: dart run tool/export_week_scenario.dart [salida.json]
// Depende de: lib/demostracion/escenario_de_una_semana.dart
// Notas: por defecto escribe build/seed/week_scenario.json, que no se versiona.
import 'dart:convert';
import 'dart:io';

import 'package:moodydo/demostracion/escenario_de_una_semana.dart';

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
