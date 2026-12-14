// Profile and Settings end to end on a simulator or device, against a REAL local API in
// development mode (see auth_e2e_test.dart for how to run). Creates one "E2E Tester" account.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

/// The text field under the label [label], scrolled into view.
Future<Finder> fieldUnder(WidgetTester t, String label) async {
  final labelFinder = find.text(label);
  if (labelFinder.evaluate().isEmpty) {
    await t.dragUntilVisible(labelFinder, find.byType(ListView).last, const Offset(0, -200));
  }
  await t.ensureVisible(labelFinder);
  await t.pump(const Duration(milliseconds: 300));
  await waitForScrollToStop(t, labelFinder);
  return find.descendant(of: find.ancestor(of: labelFinder, matching: find.byType(Column)).first, matching: find.byType(TextField));
}

Future<void> openFromMore(WidgetTester t, String item) async {
  await tapText(t, 'More');
  await waitFor(t, find.text(item));
  await t.pump(const Duration(milliseconds: 400));
  await tapText(t, item);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('edit the profile (the real server formats the phone) and the settings', (t) async {
    final email = 'e2e-account-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    await const FlutterSecureStorage().deleteAll();
    final errorWidgetBuilder = ErrorWidget.builder;
    app.main();
    try {
      await waitForPage(t, find.text('No account yet?'));
      await signUp(t, email, 'account-pass-1');
      await answerFaceIdOffer(t, turnOn: false);

      // Profile
      await openFromMore(t, 'Profile');
      await waitForPage(t, find.text('Personal information'));
      await t.enterText(await fieldUnder(t, 'Professional title (optional)'), 'Brand designer');
      await t.enterText(await fieldUnder(t, 'Phone (optional)'), '+234 12'); // too short to be a number
      await tapText(t, 'Save profile');
      await waitFor(t, find.text('Enter a valid phone number with its country code, e.g. +1 415 555 0132.'));

      await t.enterText(await fieldUnder(t, 'Phone (optional)'), '+234 803 123 4567');
      await tapText(t, 'Save profile');
      await waitFor(t, find.text('Profile saved.'));
      expect(find.widgetWithText(TextFormField, '+2348031234567'), findsOneWidget, reason: 'as the server saved it');

      await t.pump(const Duration(seconds: 5)); // let the message close
      await t.tap(find.byTooltip('Back'));
      await waitFor(t, find.text('Log out')); // back on More

      // Settings
      await openFromMore(t, 'Settings');
      await waitForPage(t, find.text('Business details'));
      await t.enterText(await fieldUnder(t, 'Business name (optional)'), 'Tester Studio');
      await t.enterText(await fieldUnder(t, 'Invoice prefix'), 'TS-');
      await tapText(t, 'Save settings');
      await waitFor(t, find.text('Settings saved.'));

      // Leave and come back: the screen loads what the server now has.
      await t.pump(const Duration(seconds: 5));
      await t.tap(find.byTooltip('Back'));
      await waitFor(t, find.text('Log out')); // back on More
      await openFromMore(t, 'Settings');
      await waitForPage(t, find.widgetWithText(TextFormField, 'Tester Studio'));
      await fieldUnder(t, 'Invoice prefix'); // further down: scroll to it
      expect(find.widgetWithText(TextFormField, 'TS-'), findsOneWidget);
    } finally {
      ErrorWidget.builder = errorWidgetBuilder;
    }
  });
}
