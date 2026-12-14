// Shared steps for the end-to-end tests in this folder.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/features/auth/auth_widgets.dart';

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

/// While a list is still moving, Flutter ignores taps on its contents. Waits for it to stop.
Future<void> waitForScrollToStop(WidgetTester t, Finder finder) async {
  final scrollables = find.ancestor(of: finder, matching: find.byType(Scrollable));
  for (var i = 0; i < 30; i++) {
    final moving = scrollables
        .evaluate()
        .any((e) => (e as StatefulElement).state is ScrollableState &&
            ((e.state as ScrollableState).position.isScrollingNotifier.value));
    if (!moving) return;
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapText(WidgetTester t, String text) async {
  final finder = find.text(text).last;
  await t.ensureVisible(finder);
  await t.pump(const Duration(milliseconds: 300));
  await waitForScrollToStop(t, finder);
  await t.tap(finder);
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> logOut(WidgetTester t) async {
  await tapText(t, 'More');
  await waitFor(t, find.text('Log out'));
  await t.pump(const Duration(milliseconds: 600));
  await tapText(t, 'Log out');
  await waitFor(t, find.text('Log out?')); // the confirm dialog
  await t.pump(const Duration(milliseconds: 400));
  await tapText(t, 'Log out');
  await waitForPage(t, find.text('No account yet?'));
}

/// After a password login on a phone with Face ID, the app offers to turn it on. Answers it.
Future<void> answerFaceIdOffer(WidgetTester t, {required bool turnOn}) async {
  await waitFor(t, find.text('New invoice'));
  final offer = find.textContaining('Log in faster with');
  for (var i = 0; i < 10 && offer.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  if (offer.evaluate().isEmpty) return; // no Face ID on this device, or already answered
  await t.pump(const Duration(milliseconds: 500));
  await tapText(t, turnOn ? 'Turn on Face ID' : 'Not now');
}

/// Signs up a brand-new account through the real screens and lands on the dashboard.
Future<void> signUp(WidgetTester t, String email, String password) async {
  await tapText(t, 'Create one');
  await waitForPage(t, find.text('Create your account'));
  await t.enterText(field('David Okafor'), 'E2E Tester');
  await t.enterText(field('you@example.com'), email);
  await tapText(t, 'Send verification code');
  await waitForPage(t, find.byType(DevCodeNotice));
  await t.enterText(find.byType(TextField), devCode(t));
  await waitForPage(t, find.text('Create your password'));
  await t.enterText(field('At least 8 characters'), password);
  await t.enterText(field('Type your password again'), password);
  await tapText(t, 'Create account');
  await waitFor(t, find.text('New invoice'));
}
