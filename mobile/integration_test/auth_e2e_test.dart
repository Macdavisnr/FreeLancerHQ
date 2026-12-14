// End to end on a simulator or device, against a REAL local API in development mode:
//
//   yarn dev:server                                   # from the repo root, API on :4000
//   cd mobile && flutter test integration_test -d <simulator id>
//
// Not part of `flutter test` or CI (it needs that API running). Each run creates one account
// named "E2E Tester" with an @freelancehq.test email in your development database.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/features/auth/auth_widgets.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:integration_test/integration_test.dart';

/// Pumps until [finder] shows up (the dashboard's animation never "settles", so no pumpAndSettle).
Future<void> waitFor(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  final onScreen = t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? w.textSpan?.toPlainText()).whereType<String>();
  throw TestFailure('Timed out waiting for $finder. On screen: ${onScreen.join(' | ')}');
}

/// Waits for [finder], then for the page's slide-in to finish, so typing lands on the new page
/// rather than the one underneath (both are on screen during the transition).
Future<void> waitForPage(WidgetTester t, Finder finder) async {
  await waitFor(t, finder);
  await t.pump(const Duration(milliseconds: 600));
}

/// The empty text field showing [hint].
Finder field(String hint) => find.widgetWithText(TextField, hint);

/// The code the API handed back in development mode, as shown on screen.
String devCode(WidgetTester t) => t.widget<DevCodeNotice>(find.byType(DevCodeNotice)).code;

Future<void> tapText(WidgetTester t, String text) async {
  final finder = find.text(text).last;
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> logOut(WidgetTester t) async {
  await tapText(t, 'More');
  await waitFor(t, find.text('Log out'));
  await tapText(t, 'Log out');
  await waitFor(t, find.text('Log out').at(1)); // the confirm dialog's button
  await tapText(t, 'Log out');
  await waitForPage(t, find.text('Use Face ID'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign up, log out, reset the password, log in with the new one', (t) async {
    final email = 'e2e-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    await TokenStorage().clear(); // start signed out
    final errorWidgetBuilder = ErrorWidget.builder; // main() swaps in the crash card
    app.main();
    try {
      await waitForPage(t, find.text('Use Face ID'));

      // Sign up
      await tapText(t, 'Create one');
      await waitForPage(t, find.text('Create your account'));
      await t.enterText(field('David Okafor'), 'E2E Tester');
      await t.enterText(field('you@example.com'), email);
      await tapText(t, 'Send verification code');
      await waitForPage(t, find.byType(DevCodeNotice));
      await t.enterText(find.byType(TextField), devCode(t));
      await waitForPage(t, find.text('Create your password'));
      await t.enterText(field('At least 8 characters'), 'first-password-1');
      await t.enterText(field('Type your password again'), 'first-password-1');
      await tapText(t, 'Create account');
      await waitFor(t, find.text('New invoice'));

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
