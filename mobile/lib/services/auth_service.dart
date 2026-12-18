import '../core/network/api_client.dart';
import '../models/user.dart';

typedef Session = ({User user, String token});

/// Auth and profile endpoints: /api/auth/* and /api/users/*.
class AuthService {
  AuthService(this._api);

  final ApiClient _api;

  Future<Session> login(String email, String password) async => _session(
      await _api.post('/auth/login', {'email': email, 'password': password}));

  Future<Session> register(String name, String email, String password) async =>
      _session(
        await _api.post('/auth/register',
            {'name': name, 'email': email, 'password': password}),
      );

  Future<User> me() async => _user(await _api.get('/auth/me'));

  Future<User> updateProfile(
          {String? name, String? email, int? dailyCapacityMinutes}) async =>
      _user(
        await _api.put('/users/profile', {
          if (name != null) 'name': name,
          if (email != null) 'email': email,
          if (dailyCapacityMinutes != null)
            'dailyCapacityMinutes': dailyCapacityMinutes,
        }),
      );

  /// Returns a fresh token: the server revokes all earlier ones.
  Future<String> changePassword(
      String currentPassword, String newPassword) async {
    final res = await _api.put('/users/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
    return res['data']['token'] as String;
  }

  /// Always answers with the same message, whether or not the email has an account.
  Future<String> requestPasswordReset(String email) async =>
      (await _api.post('/auth/forgot-password', {'email': email}))['message']
          as String;

  Future<void> resetPassword(
          String email, String code, String newPassword) async =>
      _api.post('/auth/reset-password',
          {'email': email, 'code': code, 'password': newPassword});

  Session _session(Map<String, dynamic> res) => (
        user: User.fromJson(res['data']['user'] as Map<String, dynamic>),
        token: res['data']['token'] as String,
      );

  User _user(Map<String, dynamic> res) =>
      User.fromJson(res['data']['user'] as Map<String, dynamic>);
}
