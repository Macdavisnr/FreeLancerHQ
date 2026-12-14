import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// The phone's own check: Face ID / Touch ID on iPhone, face or fingerprint on Android.
/// An interface so tests can use a fake instead of the real prompt.
abstract class Biometrics {
  /// Is there something enrolled that we can ask for?
  Future<bool> isAvailable();

  /// What to call it on buttons: "Face ID", "Touch ID" or "Fingerprint".
  Future<String> label();

  /// Shows the system prompt. True = it's them; false = they cancelled or it didn't match.
  Future<bool> check(String reason);
}

class DeviceBiometrics implements Biometrics {
  final _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported() && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String> label() async {
    final kinds = await _auth.getAvailableBiometrics().catchError((_) => <BiometricType>[]);
    if (defaultTargetPlatform == TargetPlatform.iOS) return kinds.contains(BiometricType.face) ? 'Face ID' : 'Touch ID';
    return 'Fingerprint';
  }

  @override
  Future<bool> check(String reason) async {
    try {
      // biometricOnly: false lets the phone fall back to its passcode after failed attempts,
      // the same as unlocking the phone.
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } on LocalAuthException {
      return false; // cancelled, locked out, nothing enrolled...: treat as "not now"
    }
  }
}

/// This phone's Face ID sign-in key (see device_keys in server/db/schema.sql), in the
/// Keychain / Keystore next to the login token. Kept on log out: that's what makes
/// "Use Face ID" on the login screen work.
class DeviceKeyStorage {
  static const _idKey = 'freelancehq.device.id';
  static const _secretKey = 'freelancehq.device.key';
  static const _askedKey = 'freelancehq.device.asked';
  final _storage = const FlutterSecureStorage();

  Future<(String id, String key)?> read() async {
    final id = await _storage.read(key: _idKey);
    final key = await _storage.read(key: _secretKey);
    return id == null || key == null ? null : (id, key);
  }

  Future<void> write(String id, String key) async {
    await _storage.write(key: _idKey, value: id);
    await _storage.write(key: _secretKey, value: key);
  }

  Future<void> clear() async {
    await _storage.delete(key: _idKey);
    await _storage.delete(key: _secretKey);
  }

  /// Set once the "Use Face ID next time?" offer was answered, so it isn't shown again.
  Future<bool> wasOffered() async => await _storage.read(key: _askedKey) == 'yes';
  Future<void> markOffered() => _storage.write(key: _askedKey, value: 'yes');
}

/// Shown in the server's list of devices.
String thisDeviceName() => defaultTargetPlatform == TargetPlatform.iOS ? 'iPhone' : 'Android phone';
