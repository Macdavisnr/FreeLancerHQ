import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:freelancehq_mobile/core/format.dart';
import 'package:freelancehq_mobile/core/theme.dart';
import 'package:freelancehq_mobile/features/calendar/calendar_screen.dart';
import 'package:freelancehq_mobile/features/calendar/event_form_screen.dart';
import 'package:freelancehq_mobile/features/invoices/invoice_detail_screen.dart';
import 'package:freelancehq_mobile/features/projects/project_detail_screen.dart';
import 'package:freelancehq_mobile/features/reports/report_api.dart';
import 'package:freelancehq_mobile/features/reports/reports_screen.dart';

import 'proposals_test.dart' show reveal, tapVisible;
import 'screens_test.dart' show FakeAdapter, clientId, projectId, pumpRealApp, smallPhone;

Future<FakeAdapter> openFromMore(WidgetTester t, String item) async {
  final (_, adapter) = await pumpRealApp(t, signedIn: true);
  await t.tap(find.text('More').last);
  await t.pumpAndSettle();
  await t.tap(find.text(item));
  await t.pumpAndSettle();
  return adapter;
}

/// The full day title the calendar shows for [d], e.g. "Tuesday 15 December".
String dayTitle(DateTime d) => DateFormat('EEEE d MMMM').format(d);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('Reports', () {
    testWidgets("this month's numbers, then every month with its profit (a loss in red)", (t) async {
      await openFromMore(t, 'Reports');
      expect(find.byType(ReportsScreen), findsOneWidget);
      expect(find.text('₦1,850,000'), findsOneWidget);
      expect(find.text('+42.9% vs last month'), findsOneWidget);
      expect(find.text('₦310,000'), findsOneWidget);
      expect(find.text('₦1,540,000'), findsWidgets); // estimated profit (and this month's row)
      expect(find.text('₦420,000'), findsOneWidget);
      expect(find.text('3 invoices'), findsOneWidget);

      // Newest month first; the month three back lost money.
      final lossMonth = DateTime(today().year, today().month - 3);
      await reveal(t, find.text(DateFormat('MMMM yyyy').format(lossMonth)));
      final loss = find.text('-₦150,000');
      await reveal(t, loss);
      expect(t.widget<Text>(loss).style?.color, AppColors.red);
      expect(t.widget<Text>(find.text('₦1,540,000').last).style?.color, AppColors.ink);
      final rows = [for (var i = 0; i < 6; i++) DateFormat('MMMM yyyy').format(DateTime(today().year, today().month - i))];
      final tops = [for (final r in rows) t.getTopLeft(find.text(r)).dy];
      expect(tops, orderedEquals([...tops]..sort()), reason: 'newest month at the top');
    });

    testWidgets('the dashboard Reports button opens it', (t) async {
      await pumpRealApp(t, signedIn: true);
      await t.tap(find.text('Reports'));
      await t.pumpAndSettle();
      expect(find.byType(ReportsScreen), findsOneWidget);
    });

    test('the export is the web\'s CSV: quoted cells, months in full, oldest first', () {
      final report = Report.fromJson({
        'revenueThisMonth': 0, 'revenueLastMonth': 0, 'expensesThisMonth': 0, 'profitThisMonth': 0,
        'outstanding': 0, 'outstandingCount': 0,
        'months': [
          {'month': '2026-11-01', 'revenue': 1200.5, 'expenses': 200, 'profit': 1000.5},
          {'month': '2026-12-01', 'revenue': 0, 'expenses': 300, 'profit': -300},
        ],
      });
      expect(reportCsv(report),
          '"Month","Revenue","Expenses","Profit"\n"November 2026","1200.5","200","1000.5"\n"December 2026","0","300","-300"');
      expect(report.revenueChange, isNull, reason: 'no % when last month was 0');
    });
  });

  group('Calendar', () {
    testWidgets("opens on today: the 6 weeks around it, today's items in the server's order", (t) async {
      final adapter = await openFromMore(t, 'Calendar');
      expect(find.byType(CalendarScreen), findsOneWidget);
      expect(find.text(DateFormat('MMMM yyyy').format(today())), findsOneWidget);
      expect(find.text('Today, ${dayTitle(today())}'), findsOneWidget);

      // 42 days from the Monday on or before the 1st.
      final (from, to) = adapter.calendarRanges.single;
      final first = DateTime.parse(from);
      expect(first.weekday, DateTime.monday);
      expect(first.isAfter(DateTime(today().year, today().month, 1)), isFalse);
      expect(DateTime.parse(to).difference(first).inDays, 41);

      // All-day items first (by kind), then the 14:00 meeting.
      await reveal(t, find.text('Kick-off call'));
      final order = ['INV-014', 'Brand site', 'Send wireframes', 'Kick-off call'];
      final tops = [for (final title in order) t.getTopLeft(find.text(title).last).dy];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.text('Invoice due · BrightLabs · Paid'), findsOneWidget);
      expect(find.text('Project deadline · BrightLabs'), findsOneWidget);
      expect(find.text('Task due · Brand site'), findsOneWidget);
      expect(find.text('Event · BrightLabs'), findsOneWidget);
      expect(find.text('14:00'), findsOneWidget);
      expect(find.text('All day'), findsNWidgets(3));
      expect(t.widget<Text>(find.text('INV-014')).style?.decoration, TextDecoration.lineThrough, reason: 'paid');
    });

    testWidgets('next month, swipe back, other days, and Today', (t) async {
      final adapter = await openFromMore(t, 'Calendar');
      final next = DateTime(today().year, today().month + 1);
      await t.tap(find.byTooltip('Next month'));
      await t.pumpAndSettle();
      expect(find.text(DateFormat('MMMM yyyy').format(next)), findsOneWidget);
      expect(adapter.calendarRanges.last.$1.compareTo(isoDate(next)), lessThanOrEqualTo(0));
      expect(find.text(dayTitle(next)), findsOneWidget, reason: 'the 1st is selected');
      expect(find.text('Nothing on this day.'), findsOneWidget);

      // Swipe right on the grid: back to this month, today selected.
      await t.fling(find.text('15').first, const Offset(300, 0), 1000);
      await t.pumpAndSettle();
      expect(find.text(DateFormat('MMMM yyyy').format(today())), findsOneWidget);
      expect(find.text('Today, ${dayTitle(today())}'), findsOneWidget);

      // Another day of this month.
      final other = today().day == 10 ? 11 : 10;
      await t.tap(find.bySemanticsLabel(RegExp('^${DateFormat('d MMMM').format(DateTime(today().year, today().month, other))}')));
      await t.pumpAndSettle();
      expect(find.text(dayTitle(DateTime(today().year, today().month, other))), findsOneWidget);

      await t.tap(find.byTooltip('Previous month'));
      await t.pumpAndSettle();
      await t.tap(find.text('Today'));
      await t.pumpAndSettle();
      expect(find.text('Today, ${dayTitle(today())}'), findsOneWidget);
      expect(find.text('Kick-off call'), findsOneWidget);
    });

    testWidgets("while a month loads it shows no old dots, and a slow older answer can't replace a newer month", (t) async {
      final adapter = await openFromMore(t, 'Calendar');
      adapter.holdCalendar = true;

      await t.tap(find.byTooltip('Next month')); // request A: next month
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets, reason: 'loading');
      expect(find.text('Nothing on this day.'), findsNothing, reason: "the old month's answer is not shown as this month's");

      await t.tap(find.byTooltip('Previous month')); // request B: back to this month
      for (var i = 0; i < 5 && adapter.heldCalendar.length < 2; i++) {
        await t.pump(const Duration(milliseconds: 20)); // the requests reach the fake a few frames later
      }
      expect(adapter.heldCalendar, hasLength(2));

      adapter.heldCalendar[1].complete(); // B answers first
      await t.pumpAndSettle();
      await reveal(t, find.text('Kick-off call'));

      adapter.heldCalendar[0].complete(); // then A, which is out of date
      await t.pumpAndSettle();
      expect(find.text(DateFormat('MMMM yyyy').format(today())), findsOneWidget);
      expect(find.text('Kick-off call'), findsOneWidget, reason: "next month's late answer is ignored");
      expect(find.text('Nothing on this day.'), findsNothing);
    });

    testWidgets('items open their invoice or project', (t) async {
      await openFromMore(t, 'Calendar');
      await tapVisible(t, find.text('INV-014'));
      expect(find.byType(InvoiceDetailScreen), findsOneWidget);
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      await tapVisible(t, find.text('Send wireframes'));
      expect(find.byType(ProjectDetailScreen), findsOneWidget);
    });

    testWidgets('new event: a title is needed, then it is saved on the chosen day', (t) async {
      final adapter = await openFromMore(t, 'Calendar');
      await t.tap(find.byTooltip('New event'));
      await t.pumpAndSettle();
      expect(find.byType(EventFormScreen), findsOneWidget);

      await t.tap(find.text('Save event'));
      await t.pumpAndSettle();
      expect(find.text('Give the event a title.'), findsOneWidget);
      expect(adapter.requests, isNot(contains('POST /events')));

      await t.enterText(find.widgetWithText(TextFormField, 'Client meeting'), 'Design review');
      await t.tap(find.text('No client'));
      await t.pumpAndSettle();
      await t.tap(find.text('BrightLabs').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Save event'));
      await t.pumpAndSettle();

      final sent = adapter.bodies['/events']!.single;
      expect(sent['title'], 'Design review');
      expect(sent['date'], isoDate(today()), reason: 'the day that was selected');
      expect(sent['time'], isNull, reason: 'all day');
      expect(sent['clientId'], clientId);
      expect(find.text('Event added.'), findsOneWidget);
      expect(find.byType(CalendarScreen), findsOneWidget);
      await reveal(t, find.text('Design review'));
    });

    testWidgets('new event with a time, on a day in another month: the calendar follows it', (t) async {
      final adapter = await openFromMore(t, 'Calendar');
      await t.tap(find.byTooltip('New event'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextFormField, 'Client meeting'), 'Invoice chat');

      // Date: the 15th of next month.
      await t.tap(find.text(longDate(today())));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Next month').last);
      await t.pumpAndSettle();
      await t.tap(find.text('15').last);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();

      // Time: 09:30, typed in the picker's text mode.
      await t.tap(find.text('All day'));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.keyboard_outlined));
      await t.pumpAndSettle();
      final boxes = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
      await t.enterText(boxes.at(0), '9');
      await t.enterText(boxes.at(1), '30');
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.text('09:30'), findsOneWidget);

      await tapVisible(t, find.text('Save event'));
      final day = DateTime(today().year, today().month + 1, 15);
      final sent = adapter.bodies['/events']!.single;
      expect(sent['date'], isoDate(day));
      // The picker shows AM/PM in this test's locale; 9:30 AM must still go to the API as 24-hour "09:30".
      expect(sent['time'], '09:30');
      expect(find.text(DateFormat('MMMM yyyy').format(day)), findsOneWidget);
      expect(find.text(dayTitle(day)), findsOneWidget);
      expect(find.text('Invoice chat'), findsOneWidget);
    });

    testWidgets('edit an event (its project link is kept), make it all day, then delete it', (t) async {
      final adapter = await openFromMore(t, 'Calendar');
      await tapVisible(t, find.text('Kick-off call'));
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('14:00'), findsOneWidget);
      expect(find.text('BrightLabs'), findsOneWidget);
      expect(find.text('Zoom link in the email.'), findsOneWidget);

      await t.enterText(find.widgetWithText(TextFormField, 'Kick-off call'), 'Kick-off call (moved)');
      await t.tap(find.byTooltip('All day'));
      await t.pump();
      await t.tap(find.text('Save event'));
      await t.pumpAndSettle();
      final sent = adapter.bodies['/events/ev-1']!.where((b) => b.isNotEmpty).single;
      expect(sent['title'], 'Kick-off call (moved)');
      expect(sent['time'], isNull);
      expect(sent['projectId'], projectId, reason: 'set on the web; the phone must not drop it');
      expect(find.text('Event updated.'), findsOneWidget);

      await tapVisible(t, find.text('Kick-off call (moved)'));
      await t.tap(find.byTooltip('Delete event'));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(adapter.events, isEmpty);
      expect(find.text('Event deleted.'), findsOneWidget);
      expect(find.text('Kick-off call (moved)'), findsNothing);
    });

    testWidgets("when the calendar can't load, the error shows and Try again works", (t) async {
      final (_, adapter) = await pumpRealApp(t, signedIn: true);
      adapter.failNextCalendarLoad = true;
      await t.tap(find.text('More').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Calendar'));
      await t.pumpAndSettle();
      expect(find.textContaining('Cannot reach the server'), findsOneWidget);
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      expect(find.textContaining('Cannot reach the server'), findsNothing);
      await reveal(t, find.text('Kick-off call'));
    });

    testWidgets('the dashboard Calendar button opens it', (t) async {
      await pumpRealApp(t, signedIn: true);
      final button = find.widgetWithText(TextButton, 'Calendar');
      await t.scrollUntilVisible(button, 300);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.byType(CalendarScreen), findsOneWidget);
    });
  });

  testWidgets('reports, calendar and the event form fit a small phone at 130% text (an overflow fails the test)', (t) async {
    await openFromMore(t, 'Reports');
    t.view.physicalSize = smallPhone * 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    await reveal(t, find.text(DateFormat('MMMM yyyy').format(DateTime(today().year, today().month - 5))));
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();

    await t.tap(find.text('Calendar'));
    await t.pumpAndSettle();
    await reveal(t, find.text('Kick-off call'));
    await tapVisible(t, find.text('Kick-off call'));
    await reveal(t, find.text('Notes (optional)'));
  });
}
