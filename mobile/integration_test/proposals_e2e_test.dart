// Proposals end to end on a simulator or device, against a REAL local API in development mode
// (see auth_e2e_test.dart for how to run). With no ANTHROPIC_API_KEY on the server, "Write it
// with AI" gets the server's "not set up" answer, which costs nothing; with a key it would be a
// real, paid request, so this test only presses it when the key is absent (it checks the answer).
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/features/projects/project_detail_screen.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('client -> proposal (prices scaled to the budget) -> sent -> accepted -> project', (t) async {
    final email = 'e2e-proposal-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    await const FlutterSecureStorage().deleteAll();
    final errorWidgetBuilder = ErrorWidget.builder;
    app.main();
    try {
      await waitForPage(t, find.text('No account yet?'));
      await signUp(t, email, 'proposal-pass-1');
      await answerFaceIdOffer(t, turnOn: false);

      // A client to write for.
      await tapText(t, 'Clients');
      await waitFor(t, find.byTooltip('Add client'));
      await hideKeyboard(t);
      await t.tap(find.byTooltip('Add client'));
      await waitForPage(t, find.text('Add client'));
      await t.enterText(field('e.g. BrightLabs'), 'Kemi Interiors');
      await t.enterText(field('team@company.com'), 'kemi@example.com');
      await tapText(t, 'Add client');
      await waitFor(t, find.text('Client added.'));
      await t.pump(const Duration(seconds: 5));

      // More -> Proposals -> +
      await tapText(t, 'More');
      await waitFor(t, find.text('Proposals'));
      await tapText(t, 'Proposals');
      await waitForPage(t, find.byTooltip('New proposal'));
      await hideKeyboard(t);
      await t.tap(find.byTooltip('New proposal'));
      await waitForPage(t, find.text('The job'));

      await hideKeyboard(t);
      await t.tap(find.byType(DropdownButtonFormField<String>).first);
      await waitFor(t, find.text('Kemi Interiors'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Kemi Interiors').last);
      await t.pump(const Duration(milliseconds: 600));
      await t.enterText(await fieldUnder(t, 'Budget (optional)'), '1000');
      await t.enterText(await fieldUnder(t, "The client's job description"), 'A new showroom website with a booking form.');
      await t.enterText(await fieldUnder(t, 'Job title'), 'Showroom website');
      await tapText(t, 'Write it with AI');
      await waitFor(t, find.textContaining('AI proposal writing is not set up yet'));

      // Write it by hand. Prices add up to 500, not the 1,000 budget.
      await t.enterText(await fieldUnder(t, 'Title'), 'Showroom website');
      await t.enterText(await fieldUnder(t, 'Summary'), 'A site that turns visits into bookings.');
      await tapText(t, 'Add deliverable');
      await t.enterText(field('What the client will receive'), 'Booking form');
      await tapText(t, 'Add price line');
      await t.enterText(field('Item').last, 'Design');
      await t.enterText(field('Amount').last, '300');
      await tapText(t, 'Add price line');
      await t.enterText(field('Item').last, 'Build'); // the new row (filled ones keep a hidden hint)
      await t.enterText(field('Amount').last, '200');
      await waitFor(t, find.textContaining('not the budget of'));
      await t.pump(const Duration(seconds: 5));
      await tapText(t, 'Save proposal');

      // The server scaled the lines to the budget: 600 + 400 = 1,000.
      await waitFor(t, find.text('Mark as sent'));
      await t.dragUntilVisible(find.text('Investment'), find.byType(ListView).last, const Offset(0, -250));
      await waitFor(t, find.text(r'$600'));
      expect(find.text(r'$400'), findsOneWidget);

      await t.pump(const Duration(seconds: 5));
      await tapText(t, 'Mark as sent');
      await waitFor(t, find.text('Client accepted'));
      await t.pump(const Duration(seconds: 5));
      await tapText(t, 'Client accepted');
      await waitFor(t, find.text('Create project'));
      await t.pump(const Duration(seconds: 5));
      await tapText(t, 'Create project');
      await waitFor(t, find.byType(ProjectDetailScreen));
      await waitFor(t, find.text('Booking form')); // the deliverable became a task
    } finally {
      ErrorWidget.builder = errorWidgetBuilder;
    }
  });
}
