import 'package:flutter/foundation.dart';
import '../../core/timing.dart';
import '../../core/api_client.dart';
import 'auth_repository.dart';
import 'face_id.dart';
import 'user.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// The "am I logged in?" state. Widgets watching it rebuild when notifyListeners() runs.
class AuthController extends ChangeNotifier {
  AuthController(this._repo, {Biometrics? biometrics, DeviceKeyStorage? deviceKeys})
      : _biometrics = biometrics ?? DeviceBiometrics(),
        _deviceKeys = deviceKeys ?? DeviceKeyStorage();
  final AuthRepository _repo;
  final Biometrics _biometrics;
  final DeviceKeyStorage _deviceKeys;

  /// For the sign-up and reset screens' middle steps, which don't change who is signed in.
  AuthRepository get repo => _repo;

  AuthStatus status = AuthStatus.unknown; // "unknown" = still checking the saved token
  User? user;
  bool signingOut = false; // shows the "Signing you out…" overlay (main.dart)

  // Face ID (see face_id.dart). Loaded by init() / loadFaceId().
  bool biometricsAvailable = false; // the phone has Face ID / Touch ID / fingerprint set up
  String biometricLabel = 'Face ID';
  bool faceIdEnabled = false; // this phone has a device key
  bool _offered = true; // the "Use Face ID next time?" offer was already answered

  /// True right after a password login (or sign-up / reset) when Face ID could be offered.
  /// AppShell shows the offer once and calls [faceIdOfferAnswered].
  bool offerFaceId = false;

  Future<void> init() async {
    await loadFaceId();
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
    offerFaceId = biometricsAvailable && !faceIdEnabled && !_offered;
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  // ───────────── Profile ─────────────

  Future<void> updateProfile({
    required String name,
    required String title,
    required String email,
    required String phone,
    required String bio,
  }) async {
    user = await _repo.updateProfile(name: name, title: title, email: email, phone: phone, bio: bio);
    notifyListeners();
  }

  /// Changes the password. The server cancels every Face ID key when it does, so this phone's is
  /// forgotten too. Returns true if Face ID was on (the screen says it was turned off).
  Future<bool> changePassword(String currentPassword, String newPassword) async {
    await _repo.changePassword(currentPassword, newPassword);
    final faceIdWasOn = faceIdEnabled;
    if (faceIdWasOn) {
      await _deviceKeys.clear();
      faceIdEnabled = false;
      notifyListeners();
    }
    return faceIdWasOn;
  }

  // ───────────── Face ID ─────────────

  Future<void> loadFaceId() async {
    try {
      biometricsAvailable = await _biometrics.isAvailable();
      if (biometricsAvailable) biometricLabel = await _biometrics.label();
      faceIdEnabled = await _deviceKeys.read() != null;
      _offered = await _deviceKeys.wasOffered();
    } catch (_) {
      biometricsAvailable = false; // no plugin / no Keychain: just don't offer it
    }
    notifyListeners();
  }

  /// "Use Face ID" on the login screen. Returns quietly if the person cancels the prompt.
  /// Throws ApiException if the server refused the key (expired, password changed...); the key
  /// is then forgotten, so the button goes away until Face ID is turned on again.
  Future<void> loginWithFaceId() async {
    final saved = await _deviceKeys.read();
    if (saved == null) return;
    if (!await _biometrics.check('Sign in to FreelanceHQ')) return;
    try {
      await _signIn(_repo.deviceLogin(saved.$1, saved.$2).then((result) async {
        await _deviceKeys.write(saved.$1, result.$2); // each key works once: keep the new one
        return result.$1;
      }));
    } on ApiException catch (e) {
      if (e.status == 401) {
        await _deviceKeys.clear();
        faceIdEnabled = false;
        notifyListeners();
      }
      rethrow;
    }
  }

  /// Turns Face ID on for this phone (signed in). Returns false if the person cancelled the prompt.
  Future<bool> enableFaceId() async {
    if (!await _biometrics.check('Turn on $biometricLabel for FreelanceHQ')) return false;
    final (id, key) = await _repo.addDevice(thisDeviceName());
    await _deviceKeys.write(id, key);
    faceIdEnabled = true;
    notifyListeners();
    return true;
  }

  /// Turns it off: forgets the key here, and asks the server to delete it (best effort, so it
  /// also works offline; an unused key expires on the server by itself).
  Future<void> disableFaceId() async {
    final saved = await _deviceKeys.read();
    await _deviceKeys.clear();
    faceIdEnabled = false;
    notifyListeners();
    if (saved != null) await _repo.removeDevice(saved.$1).catchError((_) {});
  }

  /// The offer after login was answered (either way): don't show it again.
  Future<void> faceIdOfferAnswered() async {
    offerFaceId = false;
    _offered = true;
    await _deviceKeys.markOffered().catchError((_) {});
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
