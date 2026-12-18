import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paceify/core/utils/date_time_utils.dart';
import 'package:paceify/models/task.dart';
import 'package:paceify/widgets/primary_button.dart';

void main() {
  test('Task.fromJson parses the API shape and converts dueDate to local time',
      () {
    final task = Task.fromJson({
      'id': 'abc',
      'title': 'Write report',
      'priority': 'high',
      'dueDate': '2030-01-01T04:30:00.000Z',
      'dueTime': '10:00',
      'estimatedMinutes': 90,
      'category': 'Work',
      'status': 'pending',
      'completedAt': null,
    });
    expect(task.priority, TaskPriority.high);
    expect(task.dueDate!.isUtc, isFalse);
    expect(task.dueDate!.toUtc(), DateTime.utc(2030, 1, 1, 4, 30));
    expect(task.isOverdue(DateTime.utc(2031)), isTrue);
    expect(task.toJson()['dueDate'], '2030-01-01T04:30:00.000Z');
  });

  test('date helpers', () {
    expect(toApiDateTime(DateTime.utc(2026, 12, 20, 9, 30)),
        '2026-12-20T09:30:00.000Z');
    expect(combineDueDate(DateTime(2026, 12, 20), '14:05'),
        DateTime(2026, 12, 20, 14, 5));
    expect(combineDueDate(DateTime(2026, 12, 20), null),
        DateTime(2026, 12, 20, 23, 59, 59));
    expect(
        localDayRange(DateTime(2026, 12, 20, 15)).from, DateTime(2026, 12, 20));
    expect(formatMinutes(90), '1h 30m');
    expect(formatMinutes(45), '45m');
    expect(formatMinutes(120), '2h');
  });

  testWidgets('PrimaryButton ignores taps while loading', (tester) async {
    var taps = 0;
    Widget build(bool loading) => MaterialApp(
          home: Scaffold(
              body: PrimaryButton(
                  label: 'Go', loading: loading, onPressed: () => taps++)),
        );

    await tester.pumpWidget(build(false));
    await tester.tap(find.text('Go'));
    expect(taps, 1);

    await tester.pumpWidget(build(true));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    expect(taps, 1);
  });
}
