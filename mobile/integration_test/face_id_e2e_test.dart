// Face ID end to end on an iOS SIMULATOR, against a REAL local API in development mode.
// The simulator has no face to scan, so the host has to answer each prompt:
//
//   xcrun simctl spawn <id> notifyutil -s com.apple.BiometricKit.enrollmentChanged 1
//   xcrun simctl spawn <id> notifyutil -p com.apple.BiometricKit.enrollmentChanged     # "enrol" a face
//   # while the test runs, keep sending "matching face":
//   while true; do xcrun simctl spawn <id> notifyutil -p com.apple.BiometricKit_Sim.pearl.match; sleep 1; done
//   flutter test integration_test/face_id_e2e_test.dart -d <id>
//
// (The Simulator app's Features > Face ID menu does the same by hand.)
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/features/auth/face_id.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('turn Face ID on after sign-up, log out, sign back in with Face ID', (t) async {
    final email = 'e2e-face-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    await const FlutterSecureStorage().deleteAll(); // signed out, never offered
    final errorWidgetBuilder = ErrorWidget.builder;
    app.main();
    try {
      await waitForPage(t, find.text('No account yet?'));
      expect(find.text('Use Face ID'), findsNothing);

      await signUp(t, email, 'face-test-pass-1');
      await waitFor(t, find.text('Log in faster with Face ID?'));
      await t.pump(const Duration(milliseconds: 500));
      await tapText(t, 'Turn on Face ID'); // the system prompt; the host answers "match"
      await waitFor(t, find.text('Face ID is on. Use it next time you log in.'));
      final firstKey = await DeviceKeyStorage().read();
      expect(firstKey, isNotNull);

      await t.pump(const Duration(seconds: 5)); // let that message close
      await logOut(t);
      await waitForPage(t, find.text('Use Face ID'));

      await tapText(t, 'Use Face ID'); // prompt again, "match" again
      await waitFor(t, find.text('New invoice'));
      final secondKey = await DeviceKeyStorage().read();
      expect(secondKey!.$1, firstKey!.$1, reason: 'same device');
      expect(secondKey.$2, isNot(firstKey.$2), reason: 'a fresh key after each Face ID login');
    } finally {
      ErrorWidget.builder = errorWidgetBuilder;
    }
  });
}
