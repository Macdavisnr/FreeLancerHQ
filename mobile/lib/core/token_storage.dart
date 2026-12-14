import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The mobile version of tokenStore in src/lib/api.ts.
/// Stored in the iOS Keychain / Android Keystore instead of localStorage.
class TokenStorage {
  static const _key = 'freelancehq.token';
  final _storage = const FlutterSecureStorage();
  String? _cached; // secure storage is slow-ish, so keep a copy in memory

  Future<String?> read() async => _cached ??= await _storage.read(key: _key);

  Future<void> write(String token) async {
    _cached = token;
    await _storage.write(key: _key, value: token);
  }

  Future<void> clear() async {
    _cached = null;
    await _storage.delete(key: _key);
  }
}
