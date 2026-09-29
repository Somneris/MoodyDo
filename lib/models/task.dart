/// Tipo de actividad. Las tareas solo tienen día y/o hora; los eventos
/// además pueden tener un plazo (deadline) — p. ej. una reunión que debe
/// cerrarse antes de cierta fecha/hora.
enum TaskType { task, event }

enum Mood { happy, neutral, fun, tired, stressed }

class Task {
  final String? id;

  final String title;

  final TaskType type;

  final DateTime? scheduledDate;

  final int? scheduledHour;

  final int? scheduledMinute;

  /// Solo aplica a eventos (TaskType.event).
  final DateTime? deadline;

  final int? importance; // 1 baja, 2 media, 3 alta

  final int? complexity;

  final int? satisfaction; // usado para inferir el "mood" mostrado en UI

  final Mood? mood;

  final int? durationMinutes;

  final String? category; // "Personal", "Trabajo", etc.

  final bool generatedByAlgorithm;

  final String? aiReason; // explicación tipo "La IA la priorizó porque..."

  Task({
    required this.id,
    required this.title,
    this.type = TaskType.task,
    this.scheduledDate,
    this.scheduledHour,
    this.scheduledMinute,
    this.deadline,
    this.importance,
    this.complexity,
    this.satisfaction,
    this.mood,
    this.durationMinutes,
    this.category,
    this.generatedByAlgorithm = false,
    this.aiReason,
  });

  Task copyWith({
    String? id,
    String? title,
    TaskType? type,
    DateTime? scheduledDate,
    int? scheduledHour,
    int? scheduledMinute,
    DateTime? deadline,
    int? importance,
    int? complexity,
    int? satisfaction,
    Mood? mood,
    int? durationMinutes,
    String? category,
    bool? generatedByAlgorithm,
    String? aiReason,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledHour: scheduledHour ?? this.scheduledHour,
      scheduledMinute: scheduledMinute ?? this.scheduledMinute,
      deadline: deadline ?? this.deadline,
      importance: importance ?? this.importance,
      complexity: complexity ?? this.complexity,
      satisfaction: satisfaction ?? this.satisfaction,
      mood: mood ?? this.mood,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      category: category ?? this.category,
      generatedByAlgorithm: generatedByAlgorithm ?? this.generatedByAlgorithm,
      aiReason: aiReason ?? this.aiReason,
    );
  }
}
