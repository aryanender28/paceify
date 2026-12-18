import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paceify/core/theme/app_colors.dart';
import 'package:paceify/core/theme/app_theme.dart';
import 'package:paceify/core/utils/date_labels.dart';
import 'package:paceify/core/utils/date_time_utils.dart';
import 'package:paceify/screens/planner/planner_screen.dart';
import 'package:paceify/screens/profile/profile_screen.dart';
import 'package:paceify/widgets/app_text_field.dart';

import 'helpers.dart';

/// Holds the saved-token read until [gate] completes, so the splash can be inspected.
class SlowStorage extends MemoryTokenStorage {
  SlowStorage([super.token]);

  final gate = Completer<void>();

  @override
  Future<String?> readValue(String key) async {
    if (key == 'paceify_jwt') await gate.future;
    return super.readValue(key);
  }
}

Finder field(String label) => find.widgetWithText(AppTextField, label);

Iterable<String> tourFlags(MemoryTokenStorage storage) =>
    storage.values.keys.where((k) => k.startsWith('paceify_tour_pending_'));

/// A cold start: drop the old widget tree (and its providers) before launching again.
Future<FakeBackend> restart(WidgetTester tester, FakeBackend backend,
    MemoryTokenStorage storage) async {
  await tester.pumpWidget(const SizedBox());
  return pumpApp(tester, const [], backend, storage);
}

Future<void> register(WidgetTester tester, String name, String email,
    {String password = 'newUserPass1'}) async {
  await tapText(tester, 'Create account'); // switch to the register form
  await tester.enterText(field('Full name'), name);
  await tester.enterText(field('Email address'), email);
  await tester.enterText(field('Password'), password);
  await tester.enterText(field('Confirm password'), password);
  await tapText(tester, 'Create account'); // submit
}

void main() {
  group('splash and session restore', () {
    testWidgets('splash shows while the saved session is checked, then Today',
        (tester) async {
      final storage = SlowStorage('saved-token');
      final backend = await pumpApp(tester, const [], null, storage);

      expect(find.text('Preparing your day'), findsOneWidget);
      expect(find.text('Paceify'), findsOneWidget);
      expect(find.text('Find your pace.'), findsOneWidget);
      // Everything on the splash sits on the screen's vertical centre line.
      final midX = tester.getCenter(find.byType(Scaffold)).dx;
      for (final text in ['Paceify', 'Find your pace.', 'Preparing your day']) {
        expect(tester.getCenter(find.text(text)).dx, closeTo(midX, 1),
            reason: text);
      }
      expect(backend.requests, isEmpty);

      storage.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Preparing your day'), findsNothing);
      expect(find.textContaining('Ada.'), findsOneWidget);
      // Restored from the saved token: one /me check, never a fresh login.
      expect(backend.sent('GET', r'/auth/me$'), hasLength(1));
      expect(backend.sent('POST', r'/auth/login$'), isEmpty);
    });

    testWidgets('without a saved session the splash goes to sign in',
        (tester) async {
      final backend =
          await pumpApp(tester, const [], null, MemoryTokenStorage());
      expect(find.text('Preparing your day'), findsNothing);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(backend.requests, isEmpty);
    });
  });

  group('forgot password', () {
    testWidgets('validates, sends a code, resets and signs in with it',
        (tester) async {
      final storage = MemoryTokenStorage();
      final backend = await pumpApp(tester, const [], null, storage);
      backend.sessions['other-device'] = 'u1'; // Ada is signed in elsewhere

      await tester.enterText(field('Email address'), 'ada@example.com');
      await tapText(tester, 'Forgot password?');
      expect(find.text('Reset your password'), findsOneWidget);
      expect(find.text('ada@example.com'), findsOneWidget); // carried over

      await tester.enterText(field('Email address'), 'not-an-email');
      await tapText(tester, 'Send reset code');
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(backend.sent('POST', r'/forgot-password$'), isEmpty);

      // An unknown address gets exactly the same answer.
      await tester.enterText(field('Email address'), 'nobody@example.com');
      await tapText(tester, 'Send reset code');
      expect(find.text('Check your email'), findsOneWidget);
      expect(find.text(resetSentMessage), findsOneWidget);
      expect(backend.resetCodes, isEmpty);

      await tapText(tester, 'Use a different email');
      await tester.enterText(field('Email address'), 'ada@example.com');
      await tapText(tester, 'Send reset code');
      expect(find.text(resetSentMessage), findsOneWidget);
      expect(backend.resetCodes['ada@example.com'], 'ABCD2345');

      await tapText(tester, 'Reset password');
      expect(find.text('Enter the 8-character code from the email'),
          findsOneWidget);
      expect(find.text('Use at least 8 characters'), findsOneWidget);

      await tester.enterText(field('Reset code'), 'ZZZZ-9999');
      await tester.enterText(field('New password'), 'freshPass99');
      await tester.enterText(field('Confirm new password'), 'different99');
      await tapText(tester, 'Reset password');
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(backend.sent('POST', r'/reset-password$'), isEmpty);

      await tester.enterText(field('Confirm new password'), 'freshPass99');
      await tapText(tester, 'Reset password');
      expect(
          find.text(
              'This reset code is invalid or has expired. Request a new one.'),
          findsOneWidget);

      await tester.enterText(field('Reset code'), 'abcd-2345');
      await tapText(tester, 'Reset password');
      expect(find.text('Password updated'), findsOneWidget);
      final sent =
          jsonDecode(backend.sent('POST', r'/reset-password$').last.body)
              as Map<String, dynamic>;
      expect(sent, {
        'email': 'ada@example.com',
        'code': 'abcd-2345',
        'password': 'freshPass99'
      });
      expect(backend.sessions.containsValue('u1'), isFalse,
          reason: 'every session is signed out');

      await tapText(tester, 'Back to sign in');
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('ada@example.com'), findsOneWidget); // prefilled
      await tester.enterText(field('Password'), 'freshPass99');
      await tapText(tester, 'Sign in');
      expect(find.textContaining('Ada.'), findsOneWidget);
    });
  });

  group('onboarding tour', () {
    testWidgets('starts after registering and walks the real screens',
        (tester) async {
      final storage = MemoryTokenStorage();
      await pumpApp(tester, const [], null, storage);
      await register(tester, 'Nora Newcomer', 'nora@example.com');

      expect(find.text('1 of 7'), findsOneWidget);
      expect(tourFlags(storage), hasLength(1));

      await tapText(tester, 'Show me around');
      expect(find.text('2 of 7'), findsOneWidget);
      expect(find.textContaining('Nora.'), findsOneWidget); // on Today

      // The app underneath can't be used mid-tour.
      await tester.tap(find.text('Profile'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('2 of 7'), findsOneWidget);
      expect(find.byType(ProfileScreen).hitTestable(), findsNothing);

      await tapText(tester, 'Next'); // 3: capacity
      await tapText(tester, 'Next'); // 4: create tasks
      expect(find.text('Create tasks'), findsOneWidget);
      await tapText(tester, 'Next'); // 5: planner
      expect(
          find.text('Shape your days without overcommitting.'), findsOneWidget);
      await tapText(tester, 'Next'); // 6: activity
      expect(find.text('No activity yet'), findsOneWidget);
      // The empty page fills the screen; the card must still sit fully on it.
      for (final label in ['6 of 7', 'Back', 'Next']) {
        final r = tester.getRect(find.text(label));
        expect(
            r.top >= 0 &&
                r.bottom <=
                    tester.view.physicalSize.height /
                        tester.view.devicePixelRatio,
            isTrue,
            reason: '$label at $r');
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      await tapText(tester, 'Back');
      expect(find.text('5 of 7'), findsOneWidget);
      await tapText(tester, 'Next');
      await tapText(tester, 'Next'); // 7: profile
      expect(find.text('7 of 7'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);

      await tapText(tester, 'Finish');
      expect(find.text('7 of 7'), findsNothing);
      expect(find.textContaining('Nora.'), findsOneWidget); // back on Today
      expect(tourFlags(storage), isEmpty);
    });

    testWidgets('survives a restart until finished, then never returns',
        (tester) async {
      final storage = MemoryTokenStorage();
      final backend = await pumpApp(tester, const [], null, storage);
      await register(tester, 'Nora Newcomer', 'nora@example.com');
      await tapText(tester, 'Show me around');

      // App killed mid-tour: it comes back on the next launch.
      await restart(tester, backend, storage);
      expect(find.text('1 of 7'), findsOneWidget);

      await tapText(tester, 'Skip');
      expect(find.text('1 of 7'), findsNothing);
      expect(tourFlags(storage), isEmpty);

      await restart(tester, backend, storage);
      expect(find.textContaining('Nora.'), findsOneWidget);
      expect(find.text('1 of 7'), findsNothing);

      // Signing in again is not a first registration.
      await logOut(tester);
      await signIn(tester, 'nora@example.com', 'newUserPass1');
      expect(find.textContaining('Nora.'), findsOneWidget);
      expect(find.text('1 of 7'), findsNothing);
    });

    testWidgets('belongs to the account that registered, not the device',
        (tester) async {
      final storage = MemoryTokenStorage();
      final backend = await pumpApp(tester, const [], null, storage);
      await register(tester, 'Nora Newcomer', 'nora@example.com');
      expect(find.text('1 of 7'), findsOneWidget);

      // Before finishing, the device ends up signed in as Ada instead.
      storage.token = 'saved-token';
      await restart(tester, backend, storage);
      expect(find.textContaining('Ada.'), findsOneWidget);
      expect(find.text('1 of 7'), findsNothing);

      await logOut(tester);
      await signIn(tester, 'nora@example.com', 'newUserPass1');
      expect(find.text('1 of 7'), findsOneWidget,
          reason: 'Nora never finished');
    });

    testWidgets('existing accounts never see it unless they replay it',
        (tester) async {
      final storage = MemoryTokenStorage('saved-token');
      await pumpApp(tester, const [], null, storage);
      expect(find.text('1 of 7'), findsNothing);

      await openTab(tester, 'Profile');
      await scrollTo(tester, find.text('Replay tutorial'), ProfileScreen);
      await tapText(tester, 'Replay tutorial');
      expect(find.text('1 of 7'), findsOneWidget);
      expect(find.textContaining('Ada.'), findsOneWidget); // starts on Today

      await tapText(tester, 'Skip');
      expect(find.text('1 of 7'), findsNothing);
      expect(tourFlags(storage), isEmpty);
    });
  });

  testWidgets('chip labels are readable in both states', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Wrap(children: [
          ChoiceChip(
              label: const Text('On'), selected: true, onSelected: (_) {}),
          ChoiceChip(
              label: const Text('Off'), selected: false, onSelected: (_) {}),
        ]),
      ),
    ));
    Color? color(String text) => tester
        .widget<DefaultTextStyle>(find
            .ancestor(
                of: find.text(text), matching: find.byType(DefaultTextStyle))
            .first)
        .style
        .color;
    expect(color('On'), AppColors.accent);
    expect(color('Off'), AppColors.ink);
  });

  testWidgets('category field: one label, suggestions fill it, custom saves',
      (tester) async {
    final backend = await pumpApp(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'New task'));
    await tester.pumpAndSettle();

    expect(find.text('Category'), findsOneWidget);
    await tester.enterText(field('Task title'), 'Repot the fern');
    await tester
        .pumpAndSettle(); // let the focused field finish scrolling itself into view

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Work'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: field('Category'), matching: find.text('Work')),
        findsOneWidget);

    await tester.enterText(field('Category'), 'Garden');
    await tester.enterText(field('Category'), '');
    await tapText(tester, 'Create task');
    expect(find.text('Enter a category'), findsOneWidget);

    await tester.enterText(field('Category'), 'Garden');
    await tapText(tester, 'Create task');
    final body = jsonDecode(backend.sent('POST', r'/tasks$').single.body)
        as Map<String, dynamic>;
    expect(body['category'], 'Garden');

    // A custom category becomes a suggestion next time.
    await tester.tap(find.widgetWithText(OutlinedButton, 'New task'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Garden'), findsOneWidget);
  });

  group('planner calendar', () {
    test('shiftMonth keeps the day and clamps to shorter months', () {
      expect(shiftMonth(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
      expect(shiftMonth(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
      expect(shiftMonth(DateTime(2027, 3, 31), -1), DateTime(2027, 2, 28));
      expect(shiftMonth(DateTime(2026, 12, 15), 1), DateTime(2027, 1, 15));
      expect(shiftMonth(DateTime(2027, 1, 15), -1), DateTime(2026, 12, 15));
    });

    testWidgets(
        'week/month switching, month navigation, selection and indicators',
        (tester) async {
      final now = DateTime.now();
      final today = dateOnly(now);
      final nextMonth = shiftMonth(today, 1);
      // Three days next month that are not the auto-selected one.
      final days = [3, 4, 5, 6]
          .where((d) => d != nextMonth.day)
          .take(3)
          .map((d) => DateTime(nextMonth.year, nextMonth.month, d))
          .toList();
      final (openDay, doneDay, emptyDay) = (days[0], days[1], days[2]);

      final backend = FakeBackend([
        apiTask(
            'o1', 'Missed call', DateTime(now.year, now.month, now.day, 0, 1)),
        apiTask('f1', 'Future plan', openDay.add(const Duration(hours: 9))),
        {
          ...apiTask('d1', 'Done early', doneDay.add(const Duration(hours: 9))),
          'status': 'completed',
          'completedAt': now.toUtc().toIso8601String(),
        },
      ]);
      await pumpApp(tester, const [], backend);
      await openTab(tester, 'Planner');

      final context = tester.element(find.byType(PlannerScreen));
      final loc = MaterialLocalizations.of(context);
      Finder cell(DateTime d, [String suffix = '']) => find.bySemanticsLabel(
          RegExp('^${RegExp.escape(loc.formatFullDate(d))}, $suffix'));
      Color? dot(DateTime d) => (tester
              .widget<Container>(find.descendant(
                  of: find.byKey(ValueKey('dot-${d.toIso8601String()}')),
                  matching: find.byType(Container)))
              .decoration as BoxDecoration)
          .color;

      // Week view (default): seven days, today flagged overdue.
      expect(cell(today, r'1 task, overdue$'), findsOneWidget);
      expect(find.text('Missed call'), findsOneWidget);

      await tapText(tester, 'Month');
      final first = DateTime(today.year, today.month, 1);
      final last = DateTime(today.year, today.month + 1, 0);
      expect(cell(first), findsOneWidget);
      expect(cell(last), findsOneWidget);
      final lead = (first.weekday % 7 - loc.firstDayOfWeekIndex + 7) % 7;
      if (lead > 0) {
        expect(cell(first.subtract(const Duration(days: 1))), findsOneWidget,
            reason: 'leading days from the previous month');
      }
      final cells = ((lead + last.day) / 7).ceil() * 7;
      if (cells > lead + last.day) {
        expect(cell(last.add(const Duration(days: 1))), findsOneWidget,
            reason: 'trailing days from the next month');
      }
      expect(cell(today, r'1 task, overdue$'), findsOneWidget);
      await scrollTo(tester, find.text('Missed call'), PlannerScreen);
      expect(find.text('Missed call'), findsOneWidget, reason: 'same day');

      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text(loc.formatMonthYear(nextMonth)), findsOneWidget);
      expect(cell(openDay, r'1 task$'), findsOneWidget);
      expect(cell(doneDay, r'1 task, all done$'), findsOneWidget);
      expect(cell(emptyDay, r'0 tasks$'), findsOneWidget);
      expect(dot(openDay), AppColors.accent);
      expect(dot(doneDay), AppColors.outline);
      expect(dot(emptyDay), Colors.transparent);

      // Pick a date in the month, then switch views: the selection is kept.
      await tester.tap(cell(openDay));
      await tester.pumpAndSettle();
      final heading = relativeDayLabel(context, openDay);
      expect(find.text(heading), findsOneWidget);
      expect(find.text('Future plan'), findsOneWidget);

      await tapText(tester, 'Week');
      expect(find.text(heading), findsOneWidget);
      expect(find.text('Future plan'), findsOneWidget);
      expect(cell(openDay, r'1 task$'), findsOneWidget);
      expect(dot(openDay), Colors.white, reason: 'selected day');

      await tapText(tester, 'Month');
      expect(find.text(loc.formatMonthYear(nextMonth)), findsOneWidget);

      // Back to today from anywhere.
      await tester.tap(find.widgetWithText(TextButton, 'Today'));
      await tester.pumpAndSettle();
      expect(find.text(loc.formatMonthYear(today)), findsOneWidget);
      expect(find.text('Missed call'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Today'), findsNothing);
    });

    testWidgets('month view fits a small phone with large text',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, [apiTask('t1', 'Something', todayAt(18))], null,
          null, const Size(320, 568));
      await openTab(tester, 'Planner');
      await tapText(tester, 'Month');
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
