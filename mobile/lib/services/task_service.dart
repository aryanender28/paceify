import '../core/network/api_client.dart';
import '../core/utils/date_time_utils.dart';
import '../models/task.dart';

/// Values accepted by GET /tasks?status=.
enum TaskFilterStatus { pending, completed, overdue, upcoming }

/// Task endpoints: /api/tasks/*. The server scopes every call to the signed-in user.
class TaskService {
  TaskService(this._api);

  final ApiClient _api;

  Future<List<Task>> list({
    TaskFilterStatus? status,
    TaskPriority? priority,
    String? category,
    String? search,
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await _api.get('/tasks', query: {
      if (status != null) 'status': status.name,
      if (priority != null) 'priority': priority.name,
      if (category != null && category.isNotEmpty) 'category': category,
      if (search != null && search.isNotEmpty) 'q': search,
      if (from != null) 'from': toApiDateTime(from),
      if (to != null) 'to': toApiDateTime(to),
    });
    return (res['data'] as List)
        .map((j) => Task.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<Task> get(String id) async => _task(await _api.get('/tasks/$id'));

  /// [data] uses the API's field names; see [Task.toJson].
  Future<Task> create(Map<String, dynamic> data) async =>
      _task(await _api.post('/tasks', data));

  Future<Task> update(String id, Map<String, dynamic> data) async =>
      _task(await _api.put('/tasks/$id', data));

  /// true completes the task, false reopens it.
  Future<Task> setCompleted(String id, bool completed) async =>
      _task(await _api.patch('/tasks/$id/complete', {'completed': completed}));

  Future<void> delete(String id) => _api.delete('/tasks/$id');

  Task _task(Map<String, dynamic> res) =>
      Task.fromJson(res['data'] as Map<String, dynamic>);
}
