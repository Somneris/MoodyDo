// Qué hace: Guarda los registros diarios de energía, uno por día local.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   demostracion/modo_demostracion.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, sincronizacion/sincronizar.dart,
//   sincronizacion/traer_datos_de_invitado.dart
// Depende de: modelos/registro_diario.dart, servicios/guardar_actividades.dart
import 'dart:convert';

import '../modelos/registro_diario.dart';
import 'guardar_actividades.dart';

/// Registros diarios de energía/ánimo, uno por día local.
class DailyLogRepository {
  DailyLogRepository({required this.storage, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const storageKey = 'moodydo.daily_logs.v1';

  final TaskStorage storage;
  final DateTime Function() _clock;
  Map<String, DailyLog>? _cache;

  /// Avisado tras cada guardado local (la sincronización lo encola).
  void Function(DailyLog log)? onSaved;

  Future<Map<String, DailyLog>> _load() async {
    if (_cache != null) return _cache!;
    final encoded = await storage.read(storageKey);
    final logs = <String, DailyLog>{};
    if (encoded != null && encoded.isNotEmpty) {
      for (final entry in (jsonDecode(encoded) as List<dynamic>)) {
        final log = DailyLog.fromJson(entry);
        if (log != null) logs[log.dateKey] = log;
      }
    }
    return _cache = logs;
  }

  Future<List<DailyLog>> loadAll() async {
    final logs = (await _load()).values.toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return List.unmodifiable(logs);
  }

  Future<DailyLog?> forDay(DateTime localDate) async =>
      (await _load())[DailyLog.keyFor(localDate)];

  /// Crea o reemplaza el registro de ese día (nunca duplica).
  Future<DailyLog> save(DailyLog log) async {
    final stamped = log.copyWith(
      updatedAt: DateTime.fromMillisecondsSinceEpoch(_clock().millisecondsSinceEpoch),
    );
    final next = Map.of(await _load())..[stamped.dateKey] = stamped;
    await _write(next);
    onSaved?.call(stamped);
    return stamped;
  }

  Future<void> _write(Map<String, DailyLog> logs) async {
    await storage.write(
      storageKey,
      jsonEncode(logs.values.map((log) => log.toJson()).toList()),
    );
    _cache = logs;
  }

  /// Fusión con la escritura más reciente por día. Devuelve si cambió algo.
  Future<bool> mergeRemote(List<DailyLog> remote) async {
    final next = Map.of(await _load());
    var changed = false;
    for (final log in remote) {
      final local = next[log.dateKey];
      if (local == null || log.updatedAt.isAfter(local.updatedAt)) {
        // Los descansos no viajan a la nube: se conservan los de aquí.
        next[log.dateKey] = log.restMinutes == 0 && local != null ? log.copyWith(restMinutes: local.restMinutes) : log;
        changed = true;
      }
    }
    if (changed) await _write(next);
    return changed;
  }
}
