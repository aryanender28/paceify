import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paceify/core/network/api_client.dart';
import 'package:paceify/core/utils/date_time_utils.dart';
import 'package:paceify/providers/task_provider.dart';
import 'package:paceify/screens/activity/activity_screen.dart';
import 'package:paceify/screens/planner/planner_screen.dart';
import 'package:paceify/screens/profile/profile_screen.dart';
import 'package:paceify/screens/today/today_screen.dart';
import 'package:paceify/services/task_service.dart';
import 'package:paceify/widgets/app_text_field.dart';
import 'package:paceify/widgets/task_tile.dart';

import 'helpers.dart';

void main() {
  testWidgets(
      'Today shows capacity and today\'s tasks; completing one updates progress',
      (tester) async {
    final today = DateTime.now();
    final backend = await pumpApp(tester, [
      apiTask('t1', 'Write report', combineDueDate(today, null), minutes: 90),
      apiTask('t2', 'Email Bob', combineDueDate(today, null)),
      apiTask('t3', 'Old chore',
          DateTime(today.year, today.month, today.day - 2, 10)),
      apiTask('t4', 'Later task',
          DateTime(today.year, today.month, today.day + 1, 10)),
    ]);

    expect(find.textContaining('Ada.'), findsOneWidget);
    expect(find.text('of 4h capacity'), findsOneWidget);
    expect(find.text('2h  planned'), findsOneWidget); // 90m + 30m
    expect(find.text('2h'), findsOneWidget); // remaining
    expect(find.text('Balanced pace'), findsOneWidget);
    expect(find.text('Overdue from earlier days · 1'), findsOneWidget);
    expect(find.text('Old chore'), findsOneWidget);
    expect(find.text('Later task'), findsNothing);
    expect(find.textContaining('0 of 2 done'), findsOneWidget);

    await scrollTo(tester, find.text('Write report'), TodayScreen);
    final reportTile = find.ancestor(
        of: find.text('Write report'), matching: find.byType(TaskTile));
    await tester.tap(find.descendant(
        of: reportTile, matching: find.byTooltip('Mark complete')));
    await tester.pumpAndSettle();

    final patch = backend.sent('PATCH', r'/tasks/t1/complete$').single;
    expect(jsonDecode(patch.body), {'completed': true});
    expect(find.text('Done · 1'), findsOneWidget);
    await scrollTo(tester, find.textContaining('1 of 2 done'), TodayScreen,
        delta: -150);
    expect(find.textContaining('1 of 2 done'), findsOneWidget);
  });

  testWidgets('New task validates the title and posts the form to the API',
      (tester) async {
    final backend = await pumpApp(tester);
    expect(find.text('Nothing planned for today yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'New task'));
    await tester.pumpAndSettle();

    final create = find.text('Create task');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Enter a title'), findsOneWidget);
    expect(backend.sent('POST', r'/tasks$'), isEmpty);

    await tester.enterText(
        find.widgetWithText(AppTextField, 'Task title'), 'Write tests');
    await tester.ensureVisible(find.text('45m'));
    await tester.tap(find.text('45m'));
    await tester.ensureVisible(find.text('High'));
    await tester.tap(find.text('High'));
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();

    final body = jsonDecode(backend.sent('POST', r'/tasks$').single.body)
        as Map<String, dynamic>;
    expect(body['title'], 'Write tests');
    expect(body['priority'], 'high');
    expect(body['estimatedMinutes'], 45);
    expect(body['category'], 'General');
    expect(body['dueTime'], isNull);
    expect(body['dueDate'], endsWith('Z'));
    expect(
        isSameDay(DateTime.parse(body['dueDate'] as String).toLocal(),
            DateTime.now()),
        isTrue);

    expect(find.text('Write tests'), findsOneWidget); // back on Today, listed
  });

  testWidgets('Profile saves daily availability through the API',
      (tester) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('ada@example.com'), findsOneWidget);

    await tester.tap(find.text('Available hours per day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final put = backend.sent('PUT', r'/users/profile$').single;
    expect(jsonDecode(put.body), {'dailyCapacityMinutes': 240});
    expect(find.text('Daily availability updated'), findsOneWidget);
  });

  test('TaskProvider drops the previous user\'s tasks when the session changes',
      () async {
    final backend = FakeBackend([apiTask('t1', 'Private', DateTime.now())]);
    final provider = TaskProvider(TaskService(
        ApiClient(httpClient: backend.client)..token = 'saved-token'));

    provider.syncUser('u1');
    await pumpEventQueue();
    expect(provider.tasks.map((t) => t.title), ['Private']);

    provider.syncUser(null);
    expect(provider.tasks, isEmpty);
    expect(provider.hasLoaded, isFalse);
  });

  testWidgets('switching accounts never shows the previous account\'s data',
      (tester) async {
    final backend =
        FakeBackend([apiTask('a1', 'Ada private plan', todayAt(23))])
          ..addTask('u2', apiTask('g1', 'Grace compiler work', todayAt(23)));
    await pumpApp(tester, const [], backend);
    expect(find.text('Ada private plan'), findsOneWidget);

    await logOut(tester);
    expect(find.text('Find your pace.'), findsOneWidget);
    expect(find.text('Ada private plan'), findsNothing);

    await signIn(tester, 'grace@example.com', 'gracePass1');
    expect(find.textContaining('Grace.'), findsOneWidget);
    expect(find.text('Grace compiler work'), findsOneWidget);
    expect(find.text('Ada private plan'), findsNothing);
    expect(find.text('of 6h capacity'), findsOneWidget); // Grace's own capacity

    await openTab(tester, 'Planner');
    await tester.enterText(
        find.widgetWithText(TextField, 'Search all tasks'), 'private');
    await tester.pumpAndSettle();
    expect(find.text('0 results'), findsOneWidget);

    await openTab(tester, 'Activity');
    final pending = find
        .ancestor(of: find.text('Pending'), matching: find.byType(Column))
        .first;
    expect(
        find.descendant(of: pending, matching: find.text('1')), findsOneWidget);

    // Every task request after the switch carried Grace's token, never Ada's.
    final afterLogin = backend.requests
        .skipWhile((r) => r.url.path != '/api/auth/login')
        .skip(1);
    expect(
        afterLogin.every(
            (r) => r.headers['Authorization']!.startsWith('Bearer token-u2-')),
        isTrue);
  });

  testWidgets(
      'server unreachable at startup keeps the saved session and retries',
      (tester) async {
    final backend = FakeBackend()..offline = true;
    final storage = MemoryTokenStorage('saved-token');
    await pumpApp(tester, const [], backend, storage);
    expect(find.text("Can't reach Paceify"), findsOneWidget);
    expect(storage.token, 'saved-token');

    backend.offline = false;
    await tapText(tester, 'Try again');
    expect(find.textContaining('Ada.'), findsOneWidget);
  });

  testWidgets('an expired token returns to sign in with an explanation',
      (tester) async {
    final storage = MemoryTokenStorage('expired-token');
    await pumpApp(tester, const [], null, storage);
    expect(find.text('Find your pace.'), findsOneWidget);
    expect(find.text('Your session expired. Please sign in again.'),
        findsOneWidget);
    expect(storage.token, isNull);
  });

  testWidgets('a token revoked mid-session signs out; wrong login is rejected',
      (tester) async {
    final backend = await pumpApp(tester);
    backend.sessions.clear(); // e.g. password changed on another device
    await openTab(tester, 'Planner');
    await tester.drag(
        find.byType(ListView).first, const Offset(0, 400)); // pull to refresh
    await tester.pumpAndSettle();
    expect(find.text('Your session expired. Please sign in again.'),
        findsOneWidget);

    await signIn(tester, 'ada@example.com', 'wrongPass99');
    expect(find.text('Invalid email or password'), findsOneWidget);
    await signIn(tester, 'ada@example.com', 'adaPass123');
    expect(find.textContaining('Ada.'), findsOneWidget);
  });

  testWidgets('leaving a task form with unsaved changes asks first',
      (tester) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'New task'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'),
        findsNothing); // untouched form just closes
    expect(find.text('Nothing planned for today yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'New task'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(AppTextField, 'Task title'), 'Half-written idea');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tapText(tester, 'Keep editing');
    expect(find.text('Half-written idea'), findsOneWidget);

    await tester.binding.handlePopRoute(); // Android system back
    await tester.pumpAndSettle();
    await tapText(tester, 'Discard');
    expect(find.text('Nothing planned for today yet.'), findsOneWidget);
    expect(backend.sent('POST', r'/tasks$'), isEmpty);
  });

  testWidgets('edit, then delete with cancel and confirm', (tester) async {
    final backend =
        await pumpApp(tester, [apiTask('t1', 'Water plants', todayAt(23))]);
    await tapText(tester, 'Water plants');

    await tester.tap(find.byTooltip('Edit task'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(AppTextField, 'Task title'), 'Water all plants');
    await tapText(tester, 'Low');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'Category'), 'Home');
    await tapText(tester, 'Save changes');
    final put = jsonDecode(backend.sent('PUT', r'/tasks/t1$').single.body)
        as Map<String, dynamic>;
    expect(put['title'], 'Water all plants');
    expect(put['priority'], 'low');
    expect(put['category'], 'Home');
    expect(find.text('Water all plants'),
        findsOneWidget); // detail screen shows the saved task
    expect(find.text('Home'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete task'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Cancel');
    expect(backend.sent('DELETE', r'/tasks/t1$'), isEmpty);
    expect(find.text('Water all plants'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete task'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete');
    expect(backend.sent('DELETE', r'/tasks/t1$'), hasLength(1));
    expect(find.text('Task deleted'), findsOneWidget);
    expect(find.text('Water all plants'), findsNothing);
    expect(find.text('Nothing planned for today yet.'), findsOneWidget);
  });

  testWidgets('duration must be 1 to 1440 minutes; description is optional',
      (tester) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'New task'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(AppTextField, 'Task title'), 'Deep work');
    final minutes = find.widgetWithText(AppTextField, 'Minutes');
    for (final bad in ['0', '1441', '12.5', '']) {
      await tester.enterText(minutes, bad);
      await tapText(tester, 'Create task');
      expect(
        find.textContaining(RegExp('between 1 and 1440|whole minutes')),
        findsOneWidget,
        reason: 'minutes "$bad" should be rejected',
      );
    }
    expect(backend.sent('POST', r'/tasks$'), isEmpty);

    await tester.enterText(minutes, '1440');
    await tapText(tester, 'Create task');
    final body = jsonDecode(backend.sent('POST', r'/tasks$').single.body)
        as Map<String, dynamic>;
    expect(body['estimatedMinutes'], 1440);
    expect(body['description'], '');
  });

  testWidgets('password change: mismatch, wrong current password, then success',
      (tester) async {
    final storage = MemoryTokenStorage('saved-token');
    final backend = await pumpApp(tester, const [], null, storage);
    await openTab(tester, 'Profile');
    await tapText(tester, 'Password');

    await tester.enterText(
        find.widgetWithText(AppTextField, 'Current password'), 'nopeNope11');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'New password'), 'newAdaPass1');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'Confirm new password'),
        'different11');
    await tapText(tester, 'Change password');
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(backend.sent('PUT', r'/users/password$'), isEmpty);

    await tester.enterText(
        find.widgetWithText(AppTextField, 'Confirm new password'),
        'newAdaPass1');
    await tapText(tester, 'Change password');
    expect(find.text('Current password is incorrect'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(AppTextField, 'Current password'), 'adaPass123');
    await tapText(tester, 'Change password');
    expect(find.text('Password changed'), findsOneWidget);
    expect(storage.token,
        startsWith('token-u1-')); // new token saved; the old one is revoked
    expect(backend.passwords['u1'], 'newAdaPass1');

    await openTab(
        tester, 'Today'); // still signed in and working with the new token
    expect(find.textContaining('Ada.'), findsOneWidget);
  });

  testWidgets('profile edits are saved and survive an app restart',
      (tester) async {
    final storage = MemoryTokenStorage('saved-token');
    final backend = await pumpApp(tester, const [], null, storage);
    await openTab(tester, 'Profile');
    await tapText(tester, 'Name and email');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'Name'), 'Ada King');
    await tapText(tester, 'Save');
    expect(find.text('Profile updated'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // "restart"
    await pumpApp(tester, const [], backend, storage);
    expect(find.textContaining('Ada.'),
        findsOneWidget); // first name from the server
    await openTab(tester, 'Profile');
    expect(find.text('Ada King'), findsOneWidget);
  });

  testWidgets(
      'completing and reopening is reflected on Today, Planner and Activity',
      (tester) async {
    await pumpApp(
        tester, [apiTask('t1', 'Ship release', todayAt(23), minutes: 90)]);
    await scrollTo(tester, find.text('Ship release'), TodayScreen);
    final tile = find.ancestor(
        of: find.text('Ship release'), matching: find.byType(TaskTile));
    await tester.tap(
        find.descendant(of: tile, matching: find.byTooltip('Mark complete')));
    await tester.pumpAndSettle();
    expect(find.text('Done · 1'), findsOneWidget);

    await openTab(tester, 'Activity');
    await scrollTo(tester, find.text('Ship release'), ActivityScreen);
    expect(find.text('Ship release'), findsOneWidget); // recent accomplishments
    expect(find.text('1h 30m'),
        findsNWidgets(2)); // time invested: 7 days and all time

    await openTab(tester, 'Planner');
    await scrollTo(tester, find.text('Ship release'), PlannerScreen);
    final plannerTile = find.ancestor(
        of: find.text('Ship release'), matching: find.byType(TaskTile));
    await tester.tap(find.descendant(
        of: plannerTile, matching: find.byTooltip('Reopen task')));
    await tester.pumpAndSettle();

    await openTab(tester, 'Activity');
    const nothingYet =
        'Nothing completed yet. Your finished tasks will collect here.';
    await scrollTo(tester, find.text(nothingYet), ActivityScreen);
    expect(find.text(nothingYet), findsOneWidget);
    await openTab(tester, 'Today');
    expect(find.text('Done · 1'), findsNothing);
    expect(find.text('1 left'), findsOneWidget);
  });

  testWidgets(
      'long content on a small screen with large text does not overflow',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final long = {
      ...apiTask('t1', 'Prepare ${'a very long and detailed ' * 7}presentation',
          todayAt(23),
          minutes: 1440),
      'description': 'Notes ' * 300,
      'category': 'Category with an unusually long name for testing',
      'priority': 'high',
    };
    final backend = FakeBackend([long, apiTask('t2', 'Short', todayAt(9))]);
    backend.users['u1']!['name'] =
        'Bartholomew Maximilian Featherstonehaugh-Worthington';
    await pumpApp(tester, const [], backend, null, const Size(320, 568));

    // Hidden tabs stay mounted in the IndexedStack, so look only inside Today.
    final longTitle = find.descendant(
        of: find.byType(TodayScreen), matching: find.textContaining('Prepare'));
    await tester.scrollUntilVisible(longTitle, 300,
        scrollable: find
            .descendant(
                of: find.byType(TodayScreen), matching: find.byType(Scrollable))
            .first);
    await tester.ensureVisible(longTitle); // to the top, clear of the FAB
    await tester.pumpAndSettle();
    // The 10-line title is taller than the visible area; tap its first line like a user would.
    await tester.tapAt(tester.getTopLeft(longTitle) + const Offset(20, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit task'));
    await tester.pumpAndSettle();
    await tester.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    for (final tab in ['Planner', 'Activity', 'Profile']) {
      await openTab(tester, tab);
    }
    await tester.scrollUntilVisible(find.text('Available hours per day'), 200,
        scrollable: find
            .descendant(
                of: find.byType(ProfileScreen),
                matching: find.byType(Scrollable))
            .first);
    await tapText(tester, 'Available hours per day');
    await tester.tapAt(const Offset(10, 10)); // dismiss sheet
    await tester.pumpAndSettle();
    // Any RenderFlex overflow would have failed the test with a FlutterError by now.
    expect(tester.takeException(), isNull);
  });
}
