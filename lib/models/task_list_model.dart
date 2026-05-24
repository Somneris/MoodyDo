class TaskListModel {
  final String id;
  final String name;
  final String emoji;
  final int taskCount;
  final bool isDefault;

  TaskListModel({
    required this.id,
    required this.name,
    required this.emoji,
    this.taskCount = 0,
    this.isDefault = false,
  });
}