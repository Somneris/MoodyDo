import 'package:moodydo/services/task_repository.dart';
import 'package:moodydo/services/user_profile_repository.dart';

/// Almacenamiento en memoria compartido por las pruebas. Sobrevive a la
/// recreación de repositorios, lo que permite simular un reinicio de la app.
class MemoryStorage implements TaskStorage, UserProfileStorage, RemovableStorage {
  final Map<String, String> values = {};
  bool failWrites = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('Escritura simulada fallida');
    values[key] = value;
  }

  @override
  Future<void> removeWhere(bool Function(String key) test) async => values.removeWhere((key, _) => test(key));
}
