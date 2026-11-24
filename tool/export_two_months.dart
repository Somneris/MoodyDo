// Qué hace: exporta dos meses de uso inventados (hasta hoy) con la forma de los
//   documentos de Firestore, para que los cargue seed_test_account.mjs.
// Uso: dart run tool/export_two_months.dart
//   $env:MOODYDO_SCENARIO="build/seed/two_months.json"; node tool/seed_test_account.mjs
// Depende de: lib/demostracion/escenario_de_dos_meses.dart
// Notas: escribe en build/seed, que no se versiona. No lleva credenciales.
import 'dart:convert';
import 'dart:io';

import 'package:moodydo/demostracion/escenario_de_dos_meses.dart';

void main() {
  final now = DateTime.now();
  final scenario = TwoMonthScenario(now);
  final tasks = scenario.build();
  final logs = scenario.dailyLogs();
  final out = File('build/seed/two_months.json');
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(
    jsonEncode({
      'scenario': 'dos-meses',
      'idPrefix': TwoMonthScenario.idPrefix,
      'updatedAtMs': now.millisecondsSinceEpoch,
      'profile': scenario.profile().toJson(),
      'tasks': [
        for (final task in tasks) {'id': task.id, 'data': task.toJson()},
      ],
      // `restMinutes` es solo del teléfono.
      'dailyLogs': [for (final log in logs) log.toJson()..remove('restMinutes')],
    }),
  );
  stdout.writeln('${tasks.length} actividades (${tasks.where((t) => t.isCompleted).length} hechas) y ${logs.length} registros en ${out.path}');
}
