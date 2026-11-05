/// Escribe las horas según la preferencia del usuario (12 o 24 horas).
///
/// Es estático para que también lo use el algoritmo, que redacta mensajes con
/// horas y no conoce la interfaz. Lo actualiza `DevicePreferences`.
class TimeFormat {
  TimeFormat._();

  static bool use24Hours = true;

  /// `14:30` o `2:30 p. m.`
  static String parts(int hour, int minute) {
    final mm = minute.toString().padLeft(2, '0');
    if (use24Hours) return '${hour.toString().padLeft(2, '0')}:$mm';
    return '${hour12(hour)}:$mm ${isPm(hour) ? 'p. m.' : 'a. m.'}';
  }

  static String clock(DateTime value) => parts(value.hour, value.minute);

  /// A partir de minutos desde medianoche; 1440 se muestra como fin de día.
  static String clockMinutes(int minutes) {
    final wrapped = minutes % (24 * 60);
    return parts(wrapped ~/ 60, wrapped % 60);
  }

  /// Hora en punto corta, para los ejes: `14:00` o `2 p. m.`
  static String hour(int hour) {
    final wrapped = hour % 24;
    if (use24Hours) return '${wrapped.toString().padLeft(2, '0')}:00';
    return '${hour12(wrapped)} ${isPm(wrapped) ? 'p. m.' : 'a. m.'}';
  }

  static int hour12(int hour) {
    final value = hour % 12;
    return value == 0 ? 12 : value;
  }

  static bool isPm(int hour) => hour >= 12;

  /// Convierte hora de 12 horas y mitad del día a 0–23.
  static int to24(int hour12, {required bool pm}) => (hour12 % 12) + (pm ? 12 : 0);
}
