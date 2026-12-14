import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/features/auth/auth_controller.dart';
import 'package:freelancehq_mobile/features/auth/face_id.dart';

import 'screens_test.dart' show pumpRealApp;

/// Stands in for the phone's Face ID prompt.
class FakeBiometrics implements Biometrics {
  FakeBiometrics({this.available = true, this.passes = true});
  bool available;
  bool passes;
  final reasons = <String>[];

  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<String> label() async => 'Face ID';
  @override
  Future<bool> check(String reason) async {
    reasons.add(reason);
    return passes;
  }
}

Future<void> logInWithPassword(WidgetTester t) async {
  await t.enterText(find.byType(TextFormField).at(0), 'david@example.com');
  await t.enterText(find.byType(TextFormField).at(1), 'right');
  await t.tap(find.text('Log in'));
  await t.pump(const Duration(milliseconds: 800));
  await t.pumpAndSettle();
}

Future<void> logOut(WidgetTester t) async {
  await t.tap(find.text('More').last);
  await t.pumpAndSettle();
  await t.ensureVisible(find.text('Log out')); // below the Face ID switch on a phone screen
  await t.pumpAndSettle();
  await t.tap(find.text('Log out'));
  await t.pumpAndSettle();
  await t.tap(find.text('Log out').last);
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  // Run as an iPhone, so the device name sent is "iPhone".
  testWidgets('offer after a password login -> on -> log out -> "Use Face ID" signs in, swapping the key', variant: TargetPlatformVariant.only(TargetPlatform.iOS), (t) async {
    final face = FakeBiometrics();
    final (auth, adapter) = await pumpRealApp(t, signedIn: false, biometrics: face);
    expect(find.text('Use Face ID'), findsNothing, reason: 'not turned on yet');

    await logInWithPassword(t);
    expect(find.text('Log in faster with Face ID?'), findsOneWidget);
    await t.tap(find.text('Turn on Face ID'));
    await t.pumpAndSettle();
    expect(face.reasons, ['Turn on Face ID for FreelanceHQ']);
    expect(adapter.bodies['/auth/devices']!.single, {'name': 'iPhone'});
    expect(await DeviceKeyStorage().read(), ('dev-1', 'key-1'));
    expect(find.text('Face ID is on. Use it next time you log in.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5)); // let the message close: it sits over the bottom of More
    await t.pumpAndSettle();

    await logOut(t);
    expect(await DeviceKeyStorage().read(), isNotNull, reason: 'logging out keeps the device key');
    expect(find.text('Use Face ID'), findsOneWidget);

    await t.tap(find.text('Use Face ID'));
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(adapter.bodies['/auth/device-login']!.single, {'deviceId': 'dev-1', 'deviceKey': 'key-1'});
    expect(auth.status, AuthStatus.signedIn);
    expect(await TokenStorage().read(), 'face-token');
    expect(await DeviceKeyStorage().read(), ('dev-1', 'key-2'), reason: 'the new key replaces the used one');
    expect(find.text('Log in faster with Face ID?'), findsNothing, reason: 'no offer when it is already on');
    expect(find.text('New invoice'), findsOneWidget);
  });

  testWidgets('"Not now" is remembered: no offer next time, and no Face ID button', (t) async {
    await pumpRealApp(t, signedIn: false, biometrics: FakeBiometrics());
    await logInWithPassword(t);
    await t.tap(find.text('Not now'));
    await t.pumpAndSettle();
    await logOut(t);
    expect(find.text('Use Face ID'), findsNothing);

    await logInWithPassword(t);
    expect(find.text('Log in faster with Face ID?'), findsNothing);
  });

  testWidgets('cancelling the Face ID prompt stays on the login screen and sends nothing', (t) async {
    final face = FakeBiometrics();
    await DeviceKeyStorage().write('dev-1', 'key-1');
    final (auth, adapter) = await pumpRealApp(t, signedIn: false, biometrics: face);
    face.passes = false;

    await t.tap(find.text('Use Face ID'));
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(auth.status, AuthStatus.signedOut);
    expect(adapter.requests, isNot(contains('POST /auth/device-login')));
    expect(find.text('Use Face ID'), findsOneWidget);
  });

  testWidgets('a key the server refuses: message, and the button goes away', (t) async {
    await DeviceKeyStorage().write('dev-1', 'stale-key');
    final (auth, adapter) = await pumpRealApp(t, signedIn: false, biometrics: FakeBiometrics());
    adapter.validDeviceKey = 'some-other-key'; // e.g. the password was changed on the web

    await t.tap(find.text('Use Face ID'));
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
    expect(auth.status, AuthStatus.signedOut);
    expect(find.textContaining('Face ID sign-in has expired'), findsOneWidget);
    expect(find.text('Use Face ID'), findsNothing);
    expect(await DeviceKeyStorage().read(), isNull);
  });

  testWidgets('the switch in More turns it off, telling the server', (t) async {
    await DeviceKeyStorage().write('dev-1', 'key-1');
    final (auth, adapter) = await pumpRealApp(t, signedIn: true, biometrics: FakeBiometrics());
    await t.tap(find.text('More').last);
    await t.pumpAndSettle();

    expect(find.text('Log in with Face ID'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(adapter.requests, contains('DELETE /auth/devices/dev-1'));
    expect(auth.faceIdEnabled, isFalse);
    expect(await DeviceKeyStorage().read(), isNull);

    // ...and back on, with a fresh key.
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(auth.faceIdEnabled, isTrue);
    expect(await DeviceKeyStorage().read(), ('dev-1', 'key-1'));
  });

  testWidgets('a phone without Face ID / fingerprint gets no offer and no switch', (t) async {
    await pumpRealApp(t, signedIn: false, biometrics: FakeBiometrics(available: false));
    await logInWithPassword(t);
    expect(find.text('Log in faster with Face ID?'), findsNothing);
    await t.tap(find.text('More').last);
    await t.pumpAndSettle();
    expect(find.text('Log in with Face ID'), findsNothing);
  });
}
