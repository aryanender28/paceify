import 'package:flutter_test/flutter_test.dart';
import 'package:paceify/core/utils/date_time_utils.dart';
import 'package:paceify/core/utils/task_insights.dart';
import 'package:paceify/models/task.dart';
import 'package:paceify/services/task_service.dart';

final now = DateTime(2026, 12, 18, 14, 0); // Friday afternoon

Task task(
  String title, {
  DateTime? due,
  bool done = false,
  DateTime? completedAt,
  int minutes = 30,
  TaskPriority priority = TaskPriority.medium,
  String category = 'General',
  String description = '',
}) =>
    Task(
      id: title,
      title: title,
      description: description,
      dueDate: due,
      estimatedMinutes: minutes,
      priority: priority,
      category: category,
      status: done ? TaskStatus.completed : TaskStatus.pending,
      completedAt: completedAt,
    );

void main() {
  group('day views', () {
    final tasks = [
      task('late today', due: DateTime(2026, 12, 18, 18)),
      task('early today', due: DateTime(2026, 12, 18, 9)),
      task('anytime today', due: combineDueDate(DateTime(2026, 12, 18), null)),
      task('yesterday', due: DateTime(2026, 12, 17, 10)),
      task('done yesterday', due: DateTime(2026, 12, 17, 10), done: true),
      task('tomorrow', due: DateTime(2026, 12, 19, 10)),
      task('undated'),
    ];

    test('tasksDueOn returns that local day sorted by due time', () {
      expect(tasksDueOn(tasks, now).map((t) => t.title), [
        'early today',
        'late today',
        'anytime today',
      ]);
    });

    test('overdueFromEarlierDays excludes today and completed tasks', () {
      expect(overdueFromEarlierDays(tasks, now).map((t) => t.title), [
        'yesterday',
      ]);
    });

    test('a task due earlier today is overdue but stays in today', () {
      expect(tasks[1].isOverdue(now), isTrue);
      expect(tasks[2].isOverdue(now), isFalse);
    });

    test('daysBetween ignores time of day', () {
      expect(daysBetween(DateTime(2026, 12, 18, 23), DateTime(2026, 12, 19, 1)),
          1);
      expect(daysBetween(now, DateTime(2026, 12, 18)), 0);
    });
  });

  group('matchesFilters', () {
    final report = task(
      'Write report',
      description: 'Quarterly numbers',
      category: 'Work',
      priority: TaskPriority.high,
      due: DateTime(2026, 12, 17),
    );
    final gym = task('Gym', category: 'Health', done: true);

    test('search covers title, description and category, case-insensitively',
        () {
      expect(matchesFilters(report, query: 'REPORT'), isTrue);
      expect(matchesFilters(report, query: 'quarterly'), isTrue);
      expect(matchesFilters(report, query: 'work'), isTrue);
      expect(matchesFilters(report, query: 'gym'), isFalse);
    });

    test('status and priority filters', () {
      expect(matchesFilters(report, status: TaskFilterStatus.overdue, now: now),
          isTrue);
      expect(matchesFilters(gym, status: TaskFilterStatus.overdue, now: now),
          isFalse);
      expect(matchesFilters(gym, status: TaskFilterStatus.completed), isTrue);
      expect(matchesFilters(gym, status: TaskFilterStatus.pending), isFalse);
      expect(matchesFilters(report, priority: TaskPriority.high), isTrue);
      expect(matchesFilters(report, priority: TaskPriority.low), isFalse);
    });
  });

  group('DayPlan', () {
    test('planned, free and completion against capacity', () {
      final plan = DayPlan([
        task('a', minutes: 90, done: true),
        task('b', minutes: 60),
      ], capacityMinutes: 240);
      expect(plan.plannedMinutes, 150);
      expect(plan.remainingMinutes, 90);
      expect(plan.completedMinutes, 90);
      expect(plan.completionRatio, 0.5);
      expect(plan.loadRatio, 0.625);
    });

    test('over capacity gives negative remaining time', () {
      final plan = DayPlan([task('a', minutes: 300)], capacityMinutes: 240);
      expect(plan.remainingMinutes, -60);
      expect(plan.loadRatio, greaterThan(1));
    });

    test('empty day', () {
      final plan = DayPlan(const [], capacityMinutes: 480);
      expect(plan.completionRatio, 0);
      expect(plan.remainingMinutes, 480);
    });
  });

  test('ActivitySummary counts, weekly trend, time invested and recent order',
      () {
    final summary = ActivitySummary.from([
      task('today',
          done: true, completedAt: DateTime(2026, 12, 18, 9), minutes: 60),
      task('today 2',
          done: true, completedAt: DateTime(2026, 12, 18, 11), minutes: 30),
      task('monday',
          done: true, completedAt: DateTime(2026, 12, 14, 9), minutes: 45),
      task('last month',
          done: true, completedAt: DateTime(2026, 11, 1), minutes: 120),
      task('open overdue', due: DateTime(2026, 12, 10)),
      task('open later', due: DateTime(2026, 12, 25)),
    ], now);

    expect(summary.completed, 4);
    expect(summary.pending, 2);
    expect(summary.overdue, 1);
    expect(summary.completionRate, closeTo(4 / 6, 1e-9));
    expect(summary.lastSevenDays.length, 7);
    expect(summary.lastSevenDays.first.day, DateTime(2026, 12, 12));
    expect(summary.lastSevenDays.last.completed, 2);
    expect(summary.completedLastSevenDays, 3);
    expect(summary.minutesLastSevenDays, 135);
    expect(summary.minutesAllTime, 255);
    expect(summary.recent.map((t) => t.title),
        ['today 2', 'today', 'monday', 'last month']);
  });
}
