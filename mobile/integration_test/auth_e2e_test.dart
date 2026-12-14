// End to end on a simulator or device, against a REAL local API in development mode:
//
//   yarn dev:server                                   # from the repo root, API on :4000
//   cd mobile && flutter test integration_test -d <simulator id>
//
// Not part of `flutter test` or CI (it needs that API running). Each run creates one account
// named "E2E Tester" with an @freelancehq.test email in your development database.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:freelancehq_mobile/features/auth/auth_widgets.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign up, log out, reset the password, log in with the new one', (t) async {
    final email = 'e2e-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    await const FlutterSecureStorage().deleteAll(); // start signed out, with no Face ID set up
    final errorWidgetBuilder = ErrorWidget.builder; // main() swaps in the crash card
    app.main();
    try {
      await waitForPage(t, find.text('No account yet?'));

      await signUp(t, email, 'first-password-1');
      await answerFaceIdOffer(t, turnOn: false); // Face ID has its own test

      await logOut(t);

      // Forgot password
      await t.enterText(field('you@example.com'), email);
      await tapText(t, 'Forgot password?');
      await waitForPage(t, find.text('Reset your password'));
      await tapText(t, 'Send code');
      await waitForPage(t, find.byType(DevCodeNotice));
      await t.enterText(find.byType(TextField), devCode(t));
      await waitForPage(t, find.text('Choose a new password'));
      await t.enterText(field('At least 8 characters'), 'second-password-2');
      await t.enterText(field('Type your password again'), 'second-password-2');
      await tapText(t, 'Save new password');
      await waitFor(t, find.text('New invoice'));

      await logOut(t);

      // The old password no longer works; the new one does.
      await t.enterText(field('you@example.com'), email);
      await t.enterText(field('Enter your password'), 'first-password-1');
      await tapText(t, 'Log in');
      await waitFor(t, find.text('Incorrect email or password.'));
      await t.enterText(find.byType(TextFormField).last, 'second-password-2');
      await tapText(t, 'Log in');
      await waitFor(t, find.text('New invoice'));
    } finally {
      ErrorWidget.builder = errorWidgetBuilder;
    }
  });
}
