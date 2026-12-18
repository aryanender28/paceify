import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../models/task.dart';
import '../services/task_service.dart';

/// The signed-in user's tasks. Today, Planner and Activity all derive their views from this list,
/// so a change made on one screen shows everywhere at once.
// shortcut: loads every task in one request; move Planner to the API's from/to/q filters
// (TaskService.list already supports them) if users grow into thousands of tasks.
class TaskProvider extends ChangeNotifier {
  TaskProvider(this._service);

  final TaskService _service;

  String? _userId;
  List<Task> _tasks = const [];
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  List<Task> get tasks => _tasks;
  bool get isLoading => _loading;
  bool get hasLoaded => _loaded;
  String? get error => _error;

  Task? byId(String id) {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  /// Follows the session: a new user starts from an empty list, never the previous user's tasks.
  void syncUser(String? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _tasks = const [];
    _loaded = false;
    _loading = false;
    _error = null;
    // Deferred because this runs inside ProxyProvider.update, during a build.
    if (userId != null) Future.microtask(load);
  }

  Future<void> load() async {
    final userId = _userId;
    if (userId == null) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final tasks = await _service.list();
      if (userId != _userId) return;
      _tasks = tasks;
      _loaded = true;
    } on ApiException catch (e) {
      if (userId == _userId) _error = e.message;
    } finally {
      if (userId == _userId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<Task> create(Map<String, dynamic> data) async {
    final userId = _userId;
    final task = await _service.create(data);
    if (userId == _userId) {
      _tasks = [..._tasks, task];
      notifyListeners();
    }
    return task;
  }

  Future<Task> update(String id, Map<String, dynamic> data) async =>
      _replace(_userId, await _service.update(id, data));

  /// true completes the task, false reopens it.
  Future<Task> setCompleted(Task task, bool completed) async =>
      _replace(_userId, await _service.setCompleted(task.id, completed));

  Future<void> delete(String id) async {
    final userId = _userId;
    try {
      await _service.delete(id);
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    if (userId != _userId) return;
    _tasks = _tasks.where((t) => t.id != id).toList();
    notifyListeners();
  }

  Task _replace(String? userId, Task updated) {
    if (userId == _userId) {
      _tasks = [for (final t in _tasks) t.id == updated.id ? updated : t];
      notifyListeners();
    }
    return updated;
  }
}
