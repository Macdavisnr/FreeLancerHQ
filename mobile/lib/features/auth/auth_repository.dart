import '../../core/api_client.dart';
import 'user.dart';

/// A one-time code was sent (sign-up or password reset). The Dart twin of the API's reply.
class CodeSent {
  CodeSent({required this.destination, required this.expiresInSeconds, required this.resendInSeconds, this.signupId, this.devCode});

  factory CodeSent.fromJson(Map<String, dynamic> json) => CodeSent(
        signupId: json['signupId'] as String?,
        destination: json['destination'] as String,
        expiresInSeconds: (json['expiresInSeconds'] as num).toInt(),
        resendInSeconds: (json['resendInSeconds'] as num).toInt(),
        devCode: json['devCode'] as String?,
      );

  /// Sign-up only: which pending sign-up the code belongs to.
  final String? signupId;

  /// Masked, e.g. "d***d@example.com".
  final String destination;
  final int expiresInSeconds;
  final int resendInSeconds;

  /// Only in development, when no email provider is set up: the code itself, so you can carry on.
  final String? devCode;
}

/// Everything that talks to /api/auth/*. Screens never build URLs themselves.
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  /// POST /api/auth/login -> { token, user }
  Future<User> login(String email, String password) async {
    final data = await _api.post('/auth/login', {'email': email, 'password': password});
    return _signedIn(data);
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

  // ── Sign-up: details -> code -> password (same three steps as the web app) ──

  /// POST /api/auth/register/start: sends a 6-digit code to the email.
  Future<CodeSent> startSignup({required String name, required String email, required String currency}) async {
    final data = await _api.post('/auth/register/start', {'name': name, 'email': email, 'channel': 'email', 'currency': currency});
    return CodeSent.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/auth/register/resend
  Future<CodeSent> resendSignupCode(String signupId) async {
    final data = await _api.post('/auth/register/resend', {'signupId': signupId});
    return CodeSent.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/auth/register/verify -> a short-lived token proving the code was right.
  Future<String> verifySignup(String signupId, String code) async {
    final data = await _api.post('/auth/register/verify', {'signupId': signupId, 'code': code});
    return data['signupToken'] as String;
  }

  /// POST /api/auth/register/complete: creates the account and signs in.
  Future<User> completeSignup(String signupToken, String password, String confirmPassword) async {
    final data = await _api.post('/auth/register/complete',
        {'signupToken': signupToken, 'password': password, 'confirmPassword': confirmPassword});
    return _signedIn(data);
  }

  // ── Forgot password: email -> code -> new password ──

  /// POST /api/auth/password/forgot. Answers the same whether or not the account exists.
  Future<CodeSent> requestPasswordReset(String email) async {
    final data = await _api.post('/auth/password/forgot', {'email': email});
    return CodeSent.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/auth/password/verify -> a short-lived reset token.
  Future<String> verifyPasswordReset(String email, String code) async {
    final data = await _api.post('/auth/password/verify', {'email': email, 'code': code});
    return data['resetToken'] as String;
  }

  /// POST /api/auth/password/reset: sets the password (logging out every other device) and signs in.
  Future<User> resetPassword(String resetToken, String password, String confirmPassword) async {
    final data = await _api.post('/auth/password/reset',
        {'resetToken': resetToken, 'password': password, 'confirmPassword': confirmPassword});
    return _signedIn(data);
  }

  // ── Profile ──

  /// PUT /api/profile. A changed email or phone comes back as not verified.
  Future<User> updateProfile({
    required String name,
    required String title,
    required String email,
    required String phone,
    required String bio,
  }) async {
    final data = await _api.put('/profile', {'name': name, 'title': title, 'email': email, 'phone': phone, 'bio': bio});
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }

  /// PUT /api/profile/password. Every other login ends (and every Face ID key); this phone
  /// gets a fresh token, which we keep.
  Future<void> changePassword(String currentPassword, String newPassword) async {
    final data = await _api.put('/profile/password', {'currentPassword': currentPassword, 'newPassword': newPassword});
    await _api.tokens.write(data['token'] as String);
  }

  // ── Face ID: a device key from the server (see device_keys in server/db/schema.sql) ──

  /// POST /api/auth/devices (signed in) -> this phone's id and key.
  Future<(String id, String key)> addDevice(String name) async {
    final data = await _api.post('/auth/devices', {'name': name});
    return (data['deviceId'] as String, data['deviceKey'] as String);
  }

  /// POST /api/auth/device-login -> signed in, plus the NEW key to keep (each one is used once).
  Future<(User, String)> deviceLogin(String id, String key) async {
    final data = await _api.post('/auth/device-login', {'deviceId': id, 'deviceKey': key});
    return (await _signedIn(data), data['deviceKey'] as String);
  }

  /// DELETE /api/auth/devices/:id (signed in)
  Future<void> removeDevice(String id) => _api.delete('/auth/devices/$id');

  /// { token, user } -> keep the token in the Keychain and return the user.
  Future<User> _signedIn(dynamic data) async {
    await _api.tokens.write(data['token'] as String);
    return User.fromJson(data['user'] as Map<String, dynamic>);
  }
}
