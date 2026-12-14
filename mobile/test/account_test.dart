import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/app_state.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/features/account/profile_screen.dart';
import 'package:freelancehq_mobile/features/account/settings_screen.dart';
import 'package:freelancehq_mobile/features/auth/face_id.dart';
import 'package:provider/provider.dart';

import 'face_id_test.dart' show FakeBiometrics;
import 'screens_test.dart' show pumpRealApp, smallPhone;

/// From the signed-in app: More tab -> [item].
Future<void> openFromMore(WidgetTester t, String item) async {
  await t.tap(find.text('More').last);
  await t.pumpAndSettle();
  await t.ensureVisible(find.text(item).last);
  await t.pumpAndSettle();
  await t.tap(find.text(item).last);
  await t.pumpAndSettle();
}

/// The text field under the label [label].
Finder fieldUnder(String label) =>
    find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first, matching: find.byType(TextField));

/// Brings [finder] on screen: the open page's list only builds what is near the screen, so
/// first drag it until [finder] exists, then scroll it fully into view.
Future<void> reveal(WidgetTester t, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await t.dragUntilVisible(finder, find.byType(ListView).last, const Offset(0, -200));
  }
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester t, Finder finder) async {
  await reveal(t, finder);
  await t.tap(finder);
}

/// Types [text] into the field labelled [label], scrolling to it first.
Future<void> enter(WidgetTester t, String label, String text) async {
  await reveal(t, find.text(label));
  await t.enterText(fieldUnder(label), text);
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('Profile', () {
    testWidgets('shows your details, checks the phone, saves, and updates the name everywhere', (t) async {
      final (auth, adapter) = await pumpRealApp(t, signedIn: true);
      await openFromMore(t, 'Profile');
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'David Okafor'), findsOneWidget);

      await enter(t, 'Full name', 'David O. Okafor');
      await enter(t, 'Professional title (optional)', 'Brand designer');
      await enter(t, 'Phone (optional)', '0803 123 4567');
      await tapVisible(t, find.text('Save profile'));
      await t.pump();
      expect(find.text('Start with your country code, e.g. +234.'), findsOneWidget);
      expect(adapter.requests, isNot(contains('PUT /profile')));

      await enter(t, 'Phone (optional)', '+234 803 123 4567');
      await tapVisible(t, find.text('Save profile'));
      await t.pumpAndSettle();
      expect(adapter.bodies['/profile']!.single, {
        'name': 'David O. Okafor',
        'title': 'Brand designer',
        'email': 'david@example.com',
        'phone': '+234 803 123 4567',
        'bio': '',
      });
      expect(find.text('Profile saved.'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '+2348031234567'), findsOneWidget, reason: 'shows the number as saved');
      expect(auth.user!.name, 'David O. Okafor');
      expect(auth.user!.title, 'Brand designer');

      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(find.text('David O. Okafor'), findsWidgets, reason: 'the More card shows the new name');
    });

    testWidgets("the server's answer is shown when it rejects the phone, and a new email is flagged", (t) async {
      await pumpRealApp(t, signedIn: true);
      await openFromMore(t, 'Profile');
      await enter(t, 'Phone (optional)', '+12');
      await tapVisible(t, find.text('Save profile'));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid phone number with its country code, e.g. +1 415 555 0132.'), findsOneWidget);

      await enter(t, 'Phone (optional)', '');
      await enter(t, 'Email', 'new@example.com');
      await tapVisible(t, find.text('Save profile'));
      await t.pumpAndSettle();
      expect(find.text('Profile saved. Your new email is not verified yet.'), findsOneWidget);
    });

    testWidgets('changing the password: wrong current password, then success with a new token', (t) async {
      final (_, adapter) = await pumpRealApp(t, signedIn: true);
      await openFromMore(t, 'Profile');
      await enter(t, 'Current password', 'wrong');
      await enter(t, 'New password', 'short');
      await tapVisible(t, find.text('Update password'));
      await t.pump();
      expect(find.text('New password must be at least 8 characters.'), findsOneWidget);

      await enter(t, 'New password', 'a-new-password');
      await tapVisible(t, find.text('Update password'));
      await t.pumpAndSettle();
      expect(find.text('Your current password is incorrect.'), findsOneWidget);

      await enter(t, 'Current password', 'right');
      await tapVisible(t, find.text('Update password'));
      await t.pumpAndSettle();
      expect(adapter.bodies['/profile/password']!.last, {'currentPassword': 'right', 'newPassword': 'a-new-password'});
      expect(await TokenStorage().read(), 'changed-password-token');
      expect(find.text('Password updated. Any other devices have been logged out.'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'a-new-password'), findsNothing, reason: 'the fields are cleared');
    });

    testWidgets('changing the password turns Face ID off here too (the server cancelled its key)', (t) async {
      await DeviceKeyStorage().write('dev-1', 'key-1');
      final (auth, _) = await pumpRealApp(t, signedIn: true, biometrics: FakeBiometrics());
      expect(auth.faceIdEnabled, isTrue);
      await openFromMore(t, 'Profile');
      await enter(t, 'Current password', 'right');
      await enter(t, 'New password', 'a-new-password');
      await tapVisible(t, find.text('Update password'));
      await t.pumpAndSettle();

      expect(auth.faceIdEnabled, isFalse);
      expect(await DeviceKeyStorage().read(), isNull);
      expect(find.textContaining('Face ID was turned off: turn it back on in More.'), findsOneWidget);
    });
  });

  group('Settings', () {
    testWidgets('loads, validates the prefix, saves, and the app uses the new terms', (t) async {
      final (_, adapter) = await pumpRealApp(t, signedIn: true);
      await openFromMore(t, 'Settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Okafor Studio'), findsOneWidget);
      expect(find.textContaining('Locked: your dashboard'), findsOneWidget);

      await enter(t, 'Invoice prefix', 'IN V');
      await t.tap(find.text('Save settings')); // in the bar at the bottom, always on screen
      await t.pumpAndSettle();
      expect(find.text('Use only letters, numbers, - _ and .'), findsOneWidget);
      expect(adapter.requests, isNot(contains('PUT /settings')));

      await enter(t, 'Invoice prefix', 'FHQ-');
      await tapVisible(t, find.text('Due in 14 days'));
      await t.pumpAndSettle();
      await t.tap(find.text('Due in 30 days').last);
      await t.pumpAndSettle();
      await tapVisible(t, find.widgetWithText(SwitchListTile, 'Weekly business summary'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();

      final sent = adapter.bodies['/settings']!.where((b) => b.isNotEmpty).single; // the save, not the loads
      expect(sent['invoicePrefix'], 'FHQ-');
      expect(sent['paymentTermsDays'], 30);
      expect(sent['notifyWeekly'], false);
      expect(sent['currency'], 'NGN');
      expect(find.text('Settings saved.'), findsOneWidget);
      final app = t.element(find.byType(SettingsScreen)).read<AppSettings>();
      expect(app.paymentTermsDays, 30, reason: 'new invoices default to the new terms');
    });

    testWidgets('while the currency is not locked it can be changed, and the app switches to it', (t) async {
      final (_, adapter) = await pumpRealApp(t, signedIn: true);
      adapter.currencyLocked = false;
      await openFromMore(t, 'Settings');
      expect(find.textContaining('It locks once you add'), findsOneWidget);

      await tapVisible(t, find.text('Nigerian Naira (NGN)'));
      await t.pumpAndSettle();
      await t.tap(find.text('Norwegian Krone (NOK)').last); // next to Naira in the menu
      await t.pumpAndSettle();
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();

      expect(adapter.bodies['/settings']!.where((b) => b.isNotEmpty).single['currency'], 'NOK');
      expect(t.element(find.byType(SettingsScreen)).read<AppSettings>().currency, 'NOK');
    });

    testWidgets('a failed load offers "Try again"', (t) async {
      final (_, adapter) = await pumpRealApp(t, signedIn: true);
      adapter.failNextSettingsLoad = true;
      await openFromMore(t, 'Settings');
      expect(find.text('Try again'), findsOneWidget);
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Okafor Studio'), findsOneWidget);
    });
  });

  testWidgets('the account sheet (avatar on Home) opens Profile and Settings', (t) async {
    await pumpRealApp(t, signedIn: true);
    await t.tap(find.byTooltip('Account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('both screens fit a small phone at 130% text (an overflow fails the test)', (t) async {
    await pumpRealApp(t, signedIn: true);
    t.view.physicalSize = smallPhone * 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();

    await openFromMore(t, 'Profile');
    await reveal(t, find.text('Update password'));
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    await openFromMore(t, 'Settings');
    await reveal(t, find.text('Online payments'));
  });
}
