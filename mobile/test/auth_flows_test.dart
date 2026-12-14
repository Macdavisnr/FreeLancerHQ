import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/features/auth/auth_controller.dart';

import 'screens_test.dart' show pumpRealApp, smallPhone;

/// The text field showing [hint] (while it's still empty).
Finder field(String hint) => find.widgetWithText(TextField, hint);

/// Lets a request to the fake server finish (it first reads the token from secure storage),
/// without fast-forwarding far enough to move the 30s resend countdown.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('sign up: details -> code (wrong, then right) -> password -> signed in on the dashboard', (t) async {
    final (auth, adapter) = await pumpRealApp(t, signedIn: false);
    await t.tap(find.text('Create one'));
    await t.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);

    // Nothing is sent until the details are valid.
    await t.tap(find.text('Send verification code'));
    await t.pump();
    expect(find.text('Name is required.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(adapter.requests, isNot(contains('POST /auth/register/start')));

    await t.enterText(field('David Okafor'), '  Ada Lovelace ');
    await t.enterText(field('you@example.com'), 'Ada@Example.com');
    await t.tap(find.text('Send verification code'));
    await settle(t);
    expect(adapter.bodies['/auth/register/start']!.single,
        {'name': 'Ada Lovelace', 'email': 'Ada@Example.com', 'channel': 'email', 'currency': 'USD'});

    // Step 2: the development code is shown, and the countdown runs.
    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.textContaining('123456'), findsOneWidget);
    expect(find.textContaining('Resend code in'), findsOneWidget);

    await t.enterText(find.byType(TextField), '000000'); // the sixth digit submits by itself
    await settle(t);
    expect(find.text('That code is not correct. 4 attempts left.'), findsOneWidget);
    expect(find.text('000000'), findsNothing, reason: 'the wrong code is cleared');

    await t.enterText(find.byType(TextField), '123456');
    await settle(t);

    // Step 3: passwords are checked before anything is sent.
    expect(find.text('Create your password'), findsOneWidget);
    await t.enterText(field('At least 8 characters'), 'short');
    await t.enterText(field('Type your password again'), 'different');
    await t.tap(find.text('Create account'));
    await t.pump();
    expect(find.text('Password must be at least 8 characters.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);

    await t.enterText(find.byType(TextFormField).at(0), 'correct-horse');
    await t.enterText(find.byType(TextFormField).at(1), 'correct-horse');
    await t.tap(find.text('Create account'));
    await t.pump();
    expect(find.text('Creating account…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 800)); // at least 0.7s, like login
    await t.pumpAndSettle();

    expect(adapter.bodies['/auth/register/complete']!.single,
        {'signupToken': 'signup-token', 'password': 'correct-horse', 'confirmPassword': 'correct-horse'});
    expect(auth.status, AuthStatus.signedIn);
    expect(auth.user!.name, 'Ada Lovelace');
    expect(await TokenStorage().read(), 'new-token');
    expect(find.text('New invoice'), findsOneWidget); // the dashboard
    expect(find.text('Create your account'), findsNothing);
  });

  testWidgets('sign up: back from the code step keeps the details and does not resend an unchanged code', (t) async {
    final (_, adapter) = await pumpRealApp(t, signedIn: false);
    await t.tap(find.text('Create one'));
    await t.pumpAndSettle();
    await t.enterText(field('David Okafor'), 'Ada');
    await t.enterText(field('you@example.com'), 'ada@example.com');
    await t.tap(find.text('Send verification code'));
    await settle(t);
    expect(find.text('Verify your email'), findsOneWidget);

    await t.binding.handlePopRoute(); // system back / swipe
    await t.pump();
    expect(find.text('Create your account'), findsOneWidget, reason: 'back goes to the previous step, not out');
    expect(find.text('Ada'), findsOneWidget);

    await t.tap(find.text('Send verification code'));
    await settle(t);
    expect(find.text('Verify your email'), findsOneWidget);
    expect(adapter.requests.where((r) => r == 'POST /auth/register/start'), hasLength(1));
  });

  testWidgets('sign up: "Resend code" appears when the countdown ends and sends a new code', (t) async {
    final (_, adapter) = await pumpRealApp(t, signedIn: false);
    await t.tap(find.text('Create one'));
    await t.pumpAndSettle();
    await t.enterText(field('David Okafor'), 'Ada');
    await t.enterText(field('you@example.com'), 'ada@example.com');
    await t.tap(find.text('Send verification code'));
    await settle(t);

    expect(find.text('Resend code in 30s'), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    expect(find.text('Resend code in 20s'), findsOneWidget);
    await t.pump(const Duration(seconds: 20));
    await t.tap(find.text('Resend code'));
    await settle(t);

    expect(adapter.requests, contains('POST /auth/register/resend'));
    expect(find.text('A new code has been sent.'), findsOneWidget);
    expect(find.text('Resend code in 30s'), findsOneWidget, reason: 'the countdown starts again');
  });

  testWidgets('forgot password: email from login -> code -> new password -> signed in', (t) async {
    final (auth, adapter) = await pumpRealApp(t, signedIn: false);
    await t.enterText(find.byType(TextFormField).at(0), 'Ada@Example.com ');
    await t.tap(find.text('Forgot password?'));
    await t.pumpAndSettle();

    expect(find.text('Reset your password'), findsOneWidget);
    expect(find.text('Ada@Example.com'), findsOneWidget, reason: 'the email typed on login is carried over');
    await t.tap(find.text('Send code'));
    await settle(t);
    expect(adapter.bodies['/auth/password/forgot']!.single, {'email': 'ada@example.com'});

    // Same answer whether or not the account exists, so the wording can't promise it was sent.
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('has an account, a 6-digit code is on its way'), findsOneWidget);

    await t.enterText(find.byType(TextField), '123456');
    await settle(t);
    expect(adapter.bodies['/auth/password/verify']!.single, {'email': 'ada@example.com', 'code': '123456'});

    expect(find.text('Choose a new password'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'brand-new-pass');
    await t.enterText(find.byType(TextFormField).at(1), 'brand-new-pass');
    await t.tap(find.text('Save new password'));
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();

    expect(adapter.bodies['/auth/password/reset']!.single,
        {'resetToken': 'reset-token', 'password': 'brand-new-pass', 'confirmPassword': 'brand-new-pass'});
    expect(auth.status, AuthStatus.signedIn);
    expect(await TokenStorage().read(), 'reset-login-token');
    expect(find.text('New invoice'), findsOneWidget);
  });

  testWidgets('every step fits a small phone at 130% text (an overflow fails the test)', (t) async {
    await pumpRealApp(t, signedIn: false);
    t.view.physicalSize = smallPhone * 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Create one'));
    await t.tap(find.text('Create one'));
    await t.pumpAndSettle();
    await t.enterText(field('David Okafor'), 'Ada Lovelace');
    await t.enterText(field('you@example.com'), 'ada@example.com');
    await t.ensureVisible(find.text('Send verification code'));
    await t.tap(find.text('Send verification code'));
    await settle(t);
    expect(find.text('Verify your email'), findsOneWidget);
    await t.enterText(find.byType(TextField), '123456');
    await settle(t);
    expect(find.text('Create your password'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'correct-horse');
    await t.enterText(find.byType(TextFormField).at(1), 'correct-horse');
    await t.ensureVisible(find.text('Create account'));
    await t.tap(find.text('Create account'));
    await t.pump(); // the busy label must fit too
    expect(find.text('Creating account…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
  });

  testWidgets('forgot password fits a small phone at 130% text', (t) async {
    await pumpRealApp(t, signedIn: false);
    t.view.physicalSize = smallPhone * 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Forgot password?'));
    await t.tap(find.text('Forgot password?'));
    await t.pumpAndSettle();
    await t.enterText(field('you@example.com'), 'ada@example.com');
    await t.ensureVisible(find.text('Send code'));
    await t.tap(find.text('Send code'));
    await settle(t);
    expect(find.text('Check your email'), findsOneWidget);
    await t.enterText(find.byType(TextField), '123456');
    await settle(t);
    expect(find.text('Choose a new password'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'brand-new-pass');
    await t.enterText(find.byType(TextFormField).at(1), 'brand-new-pass');
    await t.ensureVisible(find.text('Save new password'));
    await t.tap(find.text('Save new password'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
    await t.pumpAndSettle();
  });

  testWidgets('forgot password: "Back to log in" returns to the login screen', (t) async {
    await pumpRealApp(t, signedIn: false);
    await t.tap(find.text('Forgot password?'));
    await t.pumpAndSettle();
    await t.tap(find.text('Back to log in'));
    await t.pumpAndSettle();
    expect(find.text('No account yet?'), findsOneWidget);
  });
}
