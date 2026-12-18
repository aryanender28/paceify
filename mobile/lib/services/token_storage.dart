import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the JWT (and small per-user flags) in the platform keychain / keystore
/// rather than plain preferences.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'paceify_jwt';
  final FlutterSecureStorage _storage;

  Future<String?> read() => readValue(_key);
  Future<void> write(String token) => writeValue(_key, token);
  Future<void> clear() => deleteValue(_key);

  Future<String?> readValue(String key) => _storage.read(key: key);
  Future<void> writeValue(String key, String value) =>
      _storage.write(key: key, value: value);
  Future<void> deleteValue(String key) => _storage.delete(key: key);
}
