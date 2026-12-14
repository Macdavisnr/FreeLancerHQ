import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/crash_handling.dart';
import 'package:freelancehq_mobile/core/widgets.dart';
import 'package:freelancehq_mobile/features/shell/app_shell.dart';

import 'screens_test.dart' show pumpRealApp;

/// A widget that always fails to build, standing in for a real bug.
class _Boom extends StatelessWidget {
  const _Boom();

  @override
  Widget build(BuildContext context) => throw StateError('test crash');
}

/// Runs [body] with the app's crash card, then puts Flutter's default back (the test
/// framework checks it's restored before the test ends, so a tearDown is too late).
Future<void> withCrashCard(Future<void> Function() body) async {
  final original = ErrorWidget.builder;
  ErrorWidget.builder = (details) => CrashCard(details: details);
  try {
    await body();
  } finally {
    ErrorWidget.builder = original;
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('a crashing screen shows the card, and "Back to home" recovers', (t) async {
    await withCrashCard(() async {
      await pumpRealApp(t, signedIn: true);

      pushScreen(t.element(find.byType(AppShell)), const Scaffold(body: _Boom()));
      await t.pumpAndSettle();
      expect(t.takeException(), isStateError);

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.textContaining('Your data is safe'), findsOneWidget);

      await t.tap(find.text('Back to home'));
      await t.pumpAndSettle();

      expect(find.text('Something went wrong'), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(find.text('₦1,850,000'), findsOneWidget); // the dashboard's revenue figure
    });
  });

  testWidgets('a small broken part shows a one-line notice instead of the full card', (t) async {
    await withCrashCard(() async {
      await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: Column(children: [SizedBox(height: 56, child: _Boom()), Text('Rest of the screen')])),
      ));
      expect(t.takeException(), isStateError);

      expect(find.text("Couldn't show this part."), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text('Rest of the screen'), findsOneWidget);
    });
  });

  testWidgets('without the app around it, the card has no restart button but still renders', (t) async {
    await withCrashCard(() async {
      await t.pumpWidget(const MaterialApp(home: _Boom()));
      expect(t.takeException(), isStateError);

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Back to home'), findsNothing);
    });
  });

  testWidgets('an error nothing caught shows a short message', (t) async {
    await t.pumpWidget(MaterialApp(scaffoldMessengerKey: scaffoldMessengerKey, home: const Scaffold()));

    expect(handleUncaughtError(Exception('lost'), StackTrace.current), isTrue);
    await t.pump();

    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });
}
