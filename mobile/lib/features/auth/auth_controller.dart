import 'package:flutter/foundation.dart';
import '../../core/timing.dart';
import 'auth_repository.dart';
import 'user.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// The "am I logged in?" state. Widgets watching it rebuild when notifyListeners() runs.
class AuthController extends ChangeNotifier {
  AuthController(this._repo);
  final AuthRepository _repo;

  /// For the sign-up and reset screens' middle steps, which don't change who is signed in.
  AuthRepository get repo => _repo;

  AuthStatus status = AuthStatus.unknown; // "unknown" = still checking the saved token
  User? user;
  bool signingOut = false; // shows the "Signing you out…" overlay (main.dart)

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
  /// Takes at least 0.7s either way, so the spinner reads as "checking", not a flicker.
  Future<void> login(String email, String password) => _signIn(_repo.login(email, password));

  /// The last step of sign-up: creates the account and signs straight in.
  Future<void> completeSignup(String signupToken, String password, String confirmPassword) =>
      _signIn(_repo.completeSignup(signupToken, password, confirmPassword));

  /// The last step of "forgot password": sets the new password and signs straight in.
  Future<void> resetPassword(String resetToken, String password, String confirmPassword) =>
      _signIn(_repo.resetPassword(resetToken, password, confirmPassword));

  Future<void> _signIn(Future<User> request) async {
    user = await atLeast(request);
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  /// Every Log out button calls this. Shows the overlay for at least 0.9s, then the login screen.
  /// Only forgets the token on this device, so it works offline too.
  Future<void> logout() async {
    if (signingOut) return; // a second tap while already signing out
    signingOut = true;
    notifyListeners();
    try {
      await atLeast(_repo.logout(), const Duration(milliseconds: 900));
    } catch (_) {
      // Keychain error: the in-memory copy is already gone, so sign out on screen anyway.
    }
    signingOut = false;
    _signedOut();
  }

  void _signedOut() {
    user = null;
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  /// Wired to ApiClient.onUnauthorized. A 401 on the login form itself is ignored,
  /// because we only act when we thought we were signed in.
  /// The session expired rather than the user choosing to leave, so no overlay: straight to login.
  void handleUnauthorized() {
    if (status == AuthStatus.signedIn) _repo.logout().then((_) => _signedOut(), onError: (_) => _signedOut());
  }
}
