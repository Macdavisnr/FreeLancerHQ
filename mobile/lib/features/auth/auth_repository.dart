import '../../core/api_client.dart';
import 'user.dart';

/// Everything that talks to /api/auth/*. Screens never build URLs themselves.
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  /// POST /api/auth/login -> { token, user }
  Future<User> login(String email, String password) async {
    final data = await _api.post('/auth/login', {'email': email, 'password': password});
    await _api.tokens.write(data['token'] as String);
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  /// On app start: if we have a saved token, ask GET /api/auth/me who it belongs to.
  Future<User?> restoreSession() async {
    if (await _api.tokens.read() == null) return null;
    try {
      final data = await _api.get('/auth/me');
      return User.fromJson(data['user'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.status == 401) {
        await _api.tokens.clear(); // expired, or password changed elsewhere
        return null;
      }
      rethrow;
    }
  }

  Future<void> logout() => _api.tokens.clear();
}
