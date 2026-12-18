import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/token_storage.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// Session state. Methods throw [ApiException] so screens can show the server's message.
class AuthProvider extends ChangeNotifier {
  AuthProvider({required ApiClient api, required TokenStorage storage})
      : _api = api,
        _storage = storage,
        _service = AuthService(api) {
    _api.onUnauthorized =
        () => logout(notice: 'Your session expired. Please sign in again.');
  }

  final ApiClient _api;
  final TokenStorage _storage;
  final AuthService _service;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;

  String? _restoreError;
  String? _notice;
  bool _showTour = false;

  AuthStatus get status => _status;
  User? get user => _user;

  /// Set when the saved session could not be checked because the server was unreachable.
  String? get restoreError => _restoreError;

  /// Shown on the sign-in screen, e.g. after a session expired.
  String? get notice => _notice;

  /// True while the guided tour should be on screen: after registering (until finished or
  /// skipped, even across restarts) or when replayed from Profile.
  bool get showTour => _showTour;

  // Per account, so another user signing in on this device never inherits it.
  static String _tourKey(String userId) => 'paceify_tour_pending_$userId';

  /// Restores a saved session on app start.
  Future<void> restoreSession() async {
    if (_restoreError != null) {
      _restoreError = null; // retrying: show the spinner again
      notifyListeners();
    }
    final token = await _storage.read();
    if (token == null) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }
    _api.token = token;
    try {
      _user = await _service.me();
      _showTour = await _tourPending(_user!.id);
      _status = AuthStatus.authenticated;
    } on ApiException catch (e) {
      // A 401 has already signed out through onUnauthorized.
      if (e.isUnauthorized) return;
      // Server unreachable: keep the saved session and offer a retry instead of a sign-in form.
      _restoreError = e.message;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async =>
      _start(await _service.login(email.trim(), password));

  Future<void> register(String name, String email, String password) async =>
      _start(await _service.register(name.trim(), email.trim(), password),
          newAccount: true);

  Future<String> requestPasswordReset(String email) =>
      _service.requestPasswordReset(email.trim());

  Future<void> resetPassword(String email, String code, String newPassword) =>
      _service.resetPassword(email.trim(), code.trim(), newPassword);

  /// Finished or skipped: never start it automatically for this account again.
  Future<void> completeTour() async {
    final id = _user?.id;
    if (id != null) await _storage.deleteValue(_tourKey(id));
    _showTour = false;
    notifyListeners();
  }

  void replayTour() {
    _showTour = true;
    notifyListeners();
  }

  /// JWTs are stateless: logging out forgets the token on this device.
  Future<void> logout({String? notice}) async {
    await _storage.clear();
    _api.token = null;
    _user = null;
    _notice = notice;
    _restoreError = null;
    _showTour = false;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> updateProfile(
      {String? name, String? email, int? dailyCapacityMinutes}) async {
    _user = await _service.updateProfile(
      name: name,
      email: email,
      dailyCapacityMinutes: dailyCapacityMinutes,
    );
    notifyListeners();
  }

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    final token = await _service.changePassword(currentPassword, newPassword);
    await _storage.write(token);
    _api.token = token;
  }

  /// A flag that can't be read must never block sign-in: treat it as "no tour".
  Future<bool> _tourPending(String userId) async {
    try {
      return await _storage.readValue(_tourKey(userId)) != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _start(Session session, {bool newAccount = false}) async {
    await _storage.write(session.token);
    final tourKey = _tourKey(session.user.id);
    if (newAccount) await _storage.writeValue(tourKey, '1');
    _showTour = newAccount || await _tourPending(session.user.id);
    _api.token = session.token;
    _user = session.user;
    _notice = null;
    _status = AuthStatus.authenticated;
    notifyListeners();
  }
}
