import '../../models/task.dart';
import '../../services/task_service.dart' show TaskFilterStatus;
import 'date_time_utils.dart';

// Pure views over the signed-in user's tasks. `now` is a parameter so tests can pin the clock.

int sumMinutes(Iterable<Task> tasks) =>
    tasks.fold(0, (sum, t) => sum + t.estimatedMinutes);

/// Earliest due first; undated tasks last.
int compareByDue(Task a, Task b) {
  if (a.dueDate == null || b.dueDate == null) {
    if (a.dueDate == b.dueDate) return a.title.compareTo(b.title);
    return a.dueDate == null ? 1 : -1;
  }
  final byDate = a.dueDate!.compareTo(b.dueDate!);
  return byDate != 0 ? byDate : a.title.compareTo(b.title);
}

List<Task> sortByDue(Iterable<Task> tasks) =>
    tasks.toList()..sort(compareByDue);

List<Task> tasksDueOn(Iterable<Task> tasks, DateTime day) => sortByDue(
    tasks.where((t) => t.dueDate != null && isSameDay(t.dueDate!, day)));

/// Pending tasks that were due on an earlier day than [now].
List<Task> overdueFromEarlierDays(Iterable<Task> tasks, DateTime now) =>
    sortByDue(tasks
        .where((t) => t.isOverdue(now) && t.dueDate!.isBefore(dateOnly(now))));

/// Same semantics as the API's status, priority and q filters.
bool matchesFilters(
  Task task, {
  String query = '',
  TaskFilterStatus? status,
  TaskPriority? priority,
  DateTime? now,
}) {
  if (priority != null && task.priority != priority) return false;
  final statusMatches = switch (status) {
    null => true,
    TaskFilterStatus.pending => !task.isCompleted,
    TaskFilterStatus.completed => task.isCompleted,
    TaskFilterStatus.overdue => task.isOverdue(now),
    TaskFilterStatus.upcoming => !task.isCompleted &&
        task.dueDate != null &&
        task.dueDate!.isAfter(now ?? DateTime.now()),
  };
  if (!statusMatches) return false;
  final q = query.trim().toLowerCase();
  return q.isEmpty ||
      '${task.title}\n${task.description}\n${task.category}'
          .toLowerCase()
          .contains(q);
}

/// One day's planned work measured against the user's daily capacity.
class DayPlan {
  DayPlan(this.tasks, {required this.capacityMinutes});

  final List<Task> tasks;
  final int capacityMinutes;

  int get plannedMinutes => sumMinutes(tasks);
  int get completedMinutes => sumMinutes(tasks.where((t) => t.isCompleted));
  int get completedCount => tasks.where((t) => t.isCompleted).length;

  /// Negative when more work is planned than the day can hold.
  int get remainingMinutes => capacityMinutes - plannedMinutes;

  double get completionRatio =>
      tasks.isEmpty ? 0 : completedCount / tasks.length;
  double get loadRatio => capacityMinutes == 0
      ? (plannedMinutes > 0 ? 1 : 0)
      : plannedMinutes / capacityMinutes;
}

class DayActivity {
  const DayActivity(this.day, this.completed, this.minutes);

  final DateTime day;
  final int completed;
  final int minutes;
}

/// Completion statistics; time invested uses estimated durations (there is no time tracking).
class ActivitySummary {
  ActivitySummary._({
    required this.total,
    required this.completed,
    required this.overdue,
    required this.lastSevenDays,
    required this.minutesAllTime,
    required this.recent,
  });

  factory ActivitySummary.from(List<Task> tasks, DateTime now) {
    final done = tasks.where((t) => t.isCompleted).toList();
    final today = dateOnly(now);
    final week = <DayActivity>[];
    for (var offset = 6; offset >= 0; offset--) {
      final day = DateTime(today.year, today.month, today.day - offset);
      final doneThatDay = done.where(
          (t) => t.completedAt != null && isSameDay(t.completedAt!, day));
      week.add(DayActivity(day, doneThatDay.length, sumMinutes(doneThatDay)));
    }
    final recent = done.where((t) => t.completedAt != null).toList()
      ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
    return ActivitySummary._(
      total: tasks.length,
      completed: done.length,
      overdue: tasks.where((t) => t.isOverdue(now)).length,
      lastSevenDays: week,
      minutesAllTime: sumMinutes(done),
      recent: recent.take(8).toList(),
    );
  }

  final int total;
  final int completed;
  final int overdue;

  /// Oldest first; the last entry is today.
  final List<DayActivity> lastSevenDays;
  final int minutesAllTime;
  final List<Task> recent;

  int get pending => total - completed;
  double get completionRate => total == 0 ? 0 : completed / total;
  int get completedLastSevenDays =>
      lastSevenDays.fold(0, (sum, d) => sum + d.completed);
  int get minutesLastSevenDays =>
      lastSevenDays.fold(0, (sum, d) => sum + d.minutes);
}
