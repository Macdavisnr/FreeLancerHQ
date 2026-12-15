// Reports and Calendar end to end on a simulator or device, against a REAL local API in
// development mode (see auth_e2e_test.dart for how to run). Leaves one expense and one event
// (09:30 on the 15th of next month) in the new account, for checking the database afterwards.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/format.dart';
import 'package:freelancehq_mobile/core/theme.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:integration_test/integration_test.dart';
import 'package:intl/intl.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("an expense shows in Reports; events are added, timed, moved to next month and deleted", (t) async {
    final email = 'e2e-calendar-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    await const FlutterSecureStorage().deleteAll();
    final errorWidgetBuilder = ErrorWidget.builder;
    app.main();
    try {
      await waitForPage(t, find.text('No account yet?'));
      await signUp(t, email, 'calendar-pass-1');
      await answerFaceIdOffer(t, turnOn: false);

      // An expense this month: the report shows it, and a loss.
      await tapText(t, 'More');
      await waitFor(t, find.text('Expenses'));
      await tapText(t, 'Expenses');
      await waitForPage(t, find.byTooltip('Add expense'));
      await hideKeyboard(t);
      await t.tap(find.byTooltip('Add expense'));
      await waitForPage(t, find.text('Save expense'));
      await t.enterText(await fieldUnder(t, 'Amount'), '2500');
      await t.enterText(field('e.g. Figma subscription'), 'Studio rent');
      await tapText(t, 'Save expense');
      await waitFor(t, find.text('Expense saved.'));
      await t.pump(const Duration(seconds: 5));
      await t.tap(find.byTooltip('Back'));
      await waitForPage(t, find.text('Reports'));

      await tapText(t, 'Reports');
      await waitForPage(t, find.text('Estimated profit'));
      expect(find.text(r'$2,500'), findsOneWidget); // expenses this month
      expect(find.text(r'-$2,500'), findsWidgets); // estimated profit, and this month's row
      await reveal(t, find.text(DateFormat('MMMM yyyy').format(today())));
      await t.dragUntilVisible(find.text(r'-$2,500').last, find.byType(ListView).last, const Offset(0, -200));
      expect(t.widget<Text>(find.text(r'-$2,500').last).style?.color, AppColors.red);
      await t.tap(find.byTooltip('Back'));
      await waitForPage(t, find.text('Calendar'));

      // Calendar: today, empty.
      await tapText(t, 'Calendar');
      await waitForPage(t, find.text('Today, ${DateFormat('EEEE d MMMM').format(today())}'));
      await waitFor(t, find.text('Nothing on this day.'));

      // A 09:30 event today, with the time typed in the picker's text mode.
      await hideKeyboard(t);
      await t.tap(find.byTooltip('New event'));
      await waitForPage(t, find.text('New event'));
      await t.enterText(field('Client meeting'), 'Studio visit');
      await tapText(t, 'All day');
      await waitFor(t, find.byIcon(Icons.keyboard_outlined));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byIcon(Icons.keyboard_outlined));
      await t.pump(const Duration(milliseconds: 600));
      final boxes = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
      await t.enterText(boxes.at(0), '9');
      await t.enterText(boxes.at(1), '30');
      await t.pump(const Duration(milliseconds: 300));
      final am = find.text('AM'); // shown when the phone uses a 12-hour clock
      if (am.evaluate().isNotEmpty) await t.tap(am.last);
      await t.tap(find.text('OK').last);
      await waitFor(t, find.text('09:30'));
      await tapText(t, 'Save event');
      await waitFor(t, find.text('Event added.'));
      await waitForPage(t, find.text('Studio visit')); // the form has finished closing
      expect(find.text('09:30'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));

      // Move it to the 15th of next month: the calendar follows.
      await tapText(t, 'Studio visit');
      await waitForPage(t, find.text('Edit event'));
      await tapText(t, longDate(today()));
      await waitFor(t, find.text('OK'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byTooltip('Next month').last);
      await t.pump(const Duration(milliseconds: 800));
      await t.tap(find.text('15').last);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('OK').last);
      final day = DateTime(today().year, today().month + 1, 15);
      await waitFor(t, find.text(longDate(day)));
      await t.pump(const Duration(milliseconds: 600));
      await tapText(t, 'Save event');
      await waitFor(t, find.text('Event updated.'));
      await waitForPage(t, find.text(DateFormat('EEEE d MMMM').format(day)));
      await waitFor(t, find.text('Studio visit'));
      expect(find.text(DateFormat('MMMM yyyy').format(day)), findsOneWidget);
      await t.pump(const Duration(seconds: 5));

      // A second, all-day event on that day, then delete it.
      await hideKeyboard(t);
      await t.tap(find.byTooltip('New event'));
      await waitForPage(t, find.text('New event'));
      await t.enterText(field('Client meeting'), 'Cancelled call');
      await tapText(t, 'Save event');
      await waitFor(t, find.text('Cancelled call'));
      await t.pump(const Duration(seconds: 5));
      await tapText(t, 'Cancelled call');
      await waitForPage(t, find.text('Edit event'));
      await hideKeyboard(t);
      await t.tap(find.byTooltip('Delete event'));
      await waitFor(t, find.text('Delete this event?'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Delete').last);
      await waitFor(t, find.text('Event deleted.'));
      await waitForPage(t, find.text('Studio visit'));
      expect(find.text('Cancelled call'), findsNothing);
      expect(find.text('Studio visit'), findsOneWidget);
    } finally {
      ErrorWidget.builder = errorWidgetBuilder;
    }
  });
}
