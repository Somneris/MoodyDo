// Qué hace: Formatea horas en 12 o 24 horas según la preferencia del usuario.
// Usado por: algorithm/agenda_replanner.dart, algorithm/placement_advisor.dart,
//   algorithm/plan_advisor.dart, algorithm/plan_explainer.dart, main.dart,
//   screens/flows.dart, screens/home_screen.dart, screens/notes_screen.dart,
//   screens/onboarding_screen.dart, screens/profile_screen.dart,
//   screens/quick_lists_screen.dart, screens/streak_screen.dart,
//   services/notification_service.dart, state/device_preferences.dart,
//   widgets/activity_list_sheet.dart, widgets/day_timeline.dart,
//   widgets/field_circles.dart, widgets/input_bar.dart, widgets/month_agenda.dart,
//   widgets/notifications_panel.dart, widgets/plan_cards.dart,
//   widgets/plan_conversation.dart, widgets/preference_editors.dart,
//   widgets/routine_editor.dart, widgets/session_scaffold.dart,
//   widgets/task_fields.dart, widgets/task_sheets.dart, widgets/ui_kit.dart,
//   widgets/why_sheet.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
// Notas: Dart puro. Toda hora visible pasa por aquí.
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
