// Qué hace: Almacenamiento en memoria para el modo demostración.
// Usado por: demostracion/cargar_datos_de_prueba.dart,
//   demostracion/modo_demostracion.dart, main.dart
// Depende de: servicios/guardar_actividades.dart, servicios/guardar_perfil.dart
import 'guardar_actividades.dart';
import 'guardar_perfil.dart';

/// Almacenamiento clave-valor en memoria. Se usa en el modo demostración y
/// en las pruebas para que los datos sintéticos nunca lleguen al
/// almacenamiento real del usuario.
class MemoryKeyValueStorage implements TaskStorage, UserProfileStorage, RemovableStorage {
  final Map<String, String> values = {};

  /// Simula fallos de escritura (pruebas de resiliencia).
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
