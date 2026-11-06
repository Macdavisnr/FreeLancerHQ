import 'package:flutter/foundation.dart';
import 'auth_repository.dart';
import 'user.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// The "am I logged in?" state. Widgets watching it rebuild when notifyListeners() runs.
class AuthController extends ChangeNotifier {
  AuthController(this._repo);
  final AuthRepository _repo;

  AuthStatus status = AuthStatus.unknown; // "unknown" = still checking the saved token
  User? user;

  Future<void> init() async {
    try {
      user = await _repo.restoreSession();
    } catch (_) {
      user = null; // offline at startup: show login; the saved token is kept for next time
    }
    status = user == null ? AuthStatus.signedOut : AuthStatus.signedIn;
    notifyListeners();
  }

  /// Throws ApiException (e.g. "Incorrect email or password.") for the screen to display.
  Future<void> login(String email, String password) async {
    user = await _repo.login(email, password);
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> logout() async {
    await _repo.logout();
    user = null;
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  /// Wired to ApiClient.onUnauthorized. A 401 on the login form itself is ignored,
  /// because we only act when we thought we were signed in.
  void handleUnauthorized() {
    if (status == AuthStatus.signedIn) logout();
  }
}
