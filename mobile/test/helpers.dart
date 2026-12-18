// Shared fakes and helpers for widget tests.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paceify/core/network/api_client.dart';
import 'package:paceify/core/utils/date_time_utils.dart';
import 'package:paceify/main.dart';
import 'package:paceify/screens/profile/profile_screen.dart';
import 'package:paceify/services/token_storage.dart';
import 'package:paceify/widgets/app_text_field.dart';

/// Secure storage stand-in: the session token plus per-user flags (onboarding tour).
class MemoryTokenStorage extends TokenStorage {
  MemoryTokenStorage([String? token]) {
    this.token = token;
  }

  final values = <String, String>{};

  String? get token => values['paceify_jwt'];
  set token(String? value) => value == null
      ? values.remove('paceify_jwt')
      : values['paceify_jwt'] = value;

  @override
  Future<String?> readValue(String key) async => values[key];
  @override
  Future<void> writeValue(String key, String value) async =>
      values[key] = value;
  @override
  Future<void> deleteValue(String key) async => values.remove(key);
}

const resetSentMessage =
    'If an account exists for that email, we have sent a reset code. It expires in 15 minutes.';

/// In-memory stand-in for the Paceify API with two accounts. Like the real server, every task
/// request is scoped to the user behind the bearer token; other users' tasks answer 404.
class FakeBackend {
  FakeBackend([List<Map<String, dynamic>> adaTasks = const []]) {
    for (final t in adaTasks) {
      tasks.add({...t, 'user': 'u1'});
    }
  }

  final tasks = <Map<String, dynamic>>[];
  final requests = <http.Request>[];
  final users = <String, Map<String, dynamic>>{
    'u1': {
      'id': 'u1',
      'name': 'Ada Lovelace',
      'email': 'ada@example.com',
      'dailyCapacityMinutes': 240
    },
    'u2': {
      'id': 'u2',
      'name': 'Grace Hopper',
      'email': 'grace@example.com',
      'dailyCapacityMinutes': 360
    },
  };
  final passwords = {'u1': 'adaPass123', 'u2': 'gracePass1'};

  /// token -> user id. 'saved-token' is Ada's session restored at startup.
  final sessions = <String, String>{'saved-token': 'u1'};

  /// Reset codes "emailed" by forgot-password, by email address.
  final resetCodes = <String, String>{};

  /// Simulates the server being unreachable.
  bool offline = false;
  var _nextId = 1;

  Map<String, dynamic> get user => users['u1']!;

  void addTask(String userId, Map<String, dynamic> task) =>
      tasks.add({...task, 'user': userId});

  http.Response _ok(Object data, [int status = 200]) =>
      http.Response(jsonEncode({'success': true, 'data': data}), status);
  http.Response _error(int status, String message) =>
      http.Response(jsonEncode({'success': false, 'message': message}), status);

  String _newSession(String userId) {
    final token = 'token-$userId-${_nextId++}';
    sessions[token] = userId;
    return token;
  }

  late final client = MockClient((request) async {
    if (offline) throw http.ClientException('Connection refused', request.url);
    requests.add(request);
    final path = request.url.path.replaceFirst('/api', '');
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;

    if (request.method == 'POST' && path == '/auth/register') {
      if (users.values.any((u) => u['email'] == body['email'])) {
        return _error(409, 'Email is already in use');
      }
      final id = 'new-user-${_nextId++}';
      users[id] = {
        'id': id,
        'name': body['name'],
        'email': body['email'],
        'dailyCapacityMinutes': 480,
      };
      passwords[id] = body['password'] as String;
      return _ok({'user': users[id], 'token': _newSession(id)}, 201);
    }
    if (request.method == 'POST' && path == '/auth/forgot-password') {
      // Same answer whether or not the account exists, like the real API.
      if (users.values.any((u) => u['email'] == body['email'])) {
        resetCodes[body['email'] as String] = 'ABCD2345';
      }
      return http.Response(
          jsonEncode({'success': true, 'message': resetSentMessage}), 200);
    }
    if (request.method == 'POST' && path == '/auth/reset-password') {
      final email = body['email'] as String;
      final code = (body['code'] as String)
          .toUpperCase()
          .replaceAll(RegExp(r'[^A-Z0-9]'), '');
      if (resetCodes[email] != code) {
        return _error(400,
            'This reset code is invalid or has expired. Request a new one.');
      }
      resetCodes.remove(email);
      final id = users.values.firstWhere((u) => u['email'] == email)['id'];
      passwords[id] = body['password'] as String;
      sessions.removeWhere((_, user) => user == id); // signs out every session
      return http.Response(
          jsonEncode({'success': true, 'message': 'Password updated.'}), 200);
    }
    if (request.method == 'POST' && path == '/auth/login') {
      for (final u in users.values) {
        if (u['email'] == body['email'] &&
            passwords[u['id']] == body['password']) {
          return _ok({'user': u, 'token': _newSession(u['id'] as String)});
        }
      }
      return _error(401, 'Invalid email or password');
    }

    final token = request.headers['Authorization']?.replaceFirst('Bearer ', '');
    final userId = sessions[token];
    if (userId == null) return _error(401, 'Invalid or expired token');

    Map<String, dynamic>? owned(String id) {
      for (final t in tasks) {
        if (t['id'] == id && t['user'] == userId) return t;
      }
      return null;
    }

    final complete = RegExp(r'^/tasks/(\w+)/complete$').firstMatch(path);
    final single = RegExp(r'^/tasks/(\w+)$').firstMatch(path);

    if (request.method == 'GET' && path == '/auth/me') {
      return _ok({'user': users[userId]!});
    }
    if (request.method == 'GET' && path == '/tasks') {
      return _ok(tasks.where((t) => t['user'] == userId).toList());
    }
    if (request.method == 'POST' && path == '/tasks') {
      final task = {
        ...body,
        'id': 'new${_nextId++}',
        'user': userId,
        'status': 'pending',
        'completedAt': null
      };
      tasks.add(task);
      return _ok(task, 201);
    }
    if (request.method == 'PATCH' && complete != null) {
      final task = owned(complete[1]!);
      if (task == null) return _error(404, 'Task not found');
      final done = body['completed'] as bool;
      task['status'] = done ? 'completed' : 'pending';
      task['completedAt'] =
          done ? DateTime.now().toUtc().toIso8601String() : null;
      return _ok(task);
    }
    if (single != null) {
      final task = owned(single[1]!);
      if (task == null) return _error(404, 'Task not found');
      if (request.method == 'PUT') {
        body.remove('user');
        task.addAll(body);
        return _ok(task);
      }
      if (request.method == 'DELETE') {
        tasks.remove(task);
        return _ok({'id': task['id']});
      }
    }
    if (request.method == 'PUT' && path == '/users/profile') {
      for (final key in ['name', 'email', 'dailyCapacityMinutes']) {
        if (body.containsKey(key)) users[userId]![key] = body[key];
      }
      return _ok({'user': users[userId]!});
    }
    if (request.method == 'PUT' && path == '/users/password') {
      if (body['currentPassword'] != passwords[userId]) {
        return _error(400, 'Current password is incorrect');
      }
      passwords[userId] = body['newPassword'] as String;
      sessions.removeWhere((_, id) => id == userId); // revoke every older token
      return _ok({'token': _newSession(userId)});
    }
    return _error(404, 'Not found');
  });

  Iterable<http.Request> sent(String method, String pathPattern) =>
      requests.where((r) =>
          r.method == method && RegExp(pathPattern).hasMatch(r.url.path));
}

Map<String, dynamic> apiTask(String id, String title, DateTime due,
        {int minutes = 30}) =>
    {
      'id': id,
      'title': title,
      'description': '',
      'priority': 'medium',
      'dueDate': toApiDateTime(due),
      'dueTime': null,
      'estimatedMinutes': minutes,
      'category': 'General',
      'status': 'pending',
      'completedAt': null,
    };

Future<FakeBackend> pumpApp(
  WidgetTester tester, [
  List<Map<String, dynamic>> tasks = const [],
  FakeBackend? backend,
  MemoryTokenStorage? storage,
  Size logicalSize = const Size(1080 / 2.75, 2400 / 2.75),
]) async {
  tester.view.devicePixelRatio = 2.75;
  tester.view.physicalSize = logicalSize * 2.75;
  addTearDown(tester.view.reset);
  backend ??= FakeBackend(tasks);
  await tester.pumpWidget(
    PaceifyApp(
        api: ApiClient(httpClient: backend.client),
        storage: storage ?? MemoryTokenStorage('saved-token')),
  );
  await tester.pumpAndSettle();
  return backend;
}

DateTime todayAt(int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, hour);
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^$label\nTab ')));
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester
      .pumpAndSettle(); // ensureVisible only scrolls; lay out before tapping
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

/// Lazy lists only build what is near the screen: scroll [screen]'s list until [finder] exists.
Future<void> scrollTo(WidgetTester tester, Finder finder, Type screen,
        {double delta = 150}) =>
    tester.scrollUntilVisible(finder, delta,
        scrollable: find
            .descendant(
                of: find.byType(screen), matching: find.byType(Scrollable))
            .first);

Future<void> logOut(WidgetTester tester) async {
  await openTab(tester, 'Profile');
  await scrollTo(tester, find.text('Log out'), ProfileScreen);
  await tapText(tester, 'Log out'); // button
  await tapText(tester, 'Log out'); // dialog confirmation
}

Future<void> signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(
      find.widgetWithText(AppTextField, 'Email address'), email);
  await tester.enterText(
      find.widgetWithText(AppTextField, 'Password'), password);
  await tapText(tester, 'Sign in');
}
