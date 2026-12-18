import '../core/utils/date_time_utils.dart';

enum TaskPriority { low, medium, high }

enum TaskStatus { pending, completed }

class Task {
  const Task({
    required this.id,
    required this.title,
    this.description = '',
    this.priority = TaskPriority.medium,
    this.dueDate,
    this.dueTime,
    this.estimatedMinutes = 30,
    this.category = 'General',
    this.status = TaskStatus.pending,
    this.completedAt,
    this.createdAt,
  });

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        priority:
            TaskPriority.values.byName(json['priority'] as String? ?? 'medium'),
        dueDate: parseApiDateTime(json['dueDate']),
        dueTime: json['dueTime'] as String?,
        estimatedMinutes: (json['estimatedMinutes'] as num?)?.toInt() ?? 30,
        category: json['category'] as String? ?? 'General',
        status:
            TaskStatus.values.byName(json['status'] as String? ?? 'pending'),
        completedAt: parseApiDateTime(json['completedAt']),
        createdAt: parseApiDateTime(json['createdAt']),
      );

  final String id;
  final String title;
  final String description;
  final TaskPriority priority;

  /// Local due moment (the API stores it as UTC).
  final DateTime? dueDate;

  /// "HH:mm" picked by the user, or null for "any time that day".
  final String? dueTime;
  final int estimatedMinutes;
  final String category;
  final TaskStatus status;
  final DateTime? completedAt;
  final DateTime? createdAt;

  bool get isCompleted => status == TaskStatus.completed;

  bool isOverdue([DateTime? now]) =>
      !isCompleted &&
      dueDate != null &&
      dueDate!.isBefore(now ?? DateTime.now());

  /// Body for POST/PUT /tasks. Status changes go through the complete endpoint instead.
  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'priority': priority.name,
        'dueDate': dueDate == null ? null : toApiDateTime(dueDate!),
        'dueTime': dueTime,
        'estimatedMinutes': estimatedMinutes,
        'category': category,
      };
}
