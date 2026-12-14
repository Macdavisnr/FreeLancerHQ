import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/features/projects/project_detail_screen.dart';
import 'package:freelancehq_mobile/features/proposals/proposal_api.dart';
import 'package:freelancehq_mobile/features/proposals/proposal_detail_screen.dart';
import 'package:freelancehq_mobile/features/proposals/proposal_form_screen.dart';
import 'package:freelancehq_mobile/features/proposals/proposals_screen.dart';

import 'screens_test.dart' show FakeAdapter, clientId, pumpRealApp, smallPhone;

Future<FakeAdapter> openProposals(WidgetTester t) async {
  final (_, adapter) = await pumpRealApp(t, signedIn: true);
  await t.tap(find.text('More').last);
  await t.pumpAndSettle();
  await t.tap(find.text('Proposals'));
  await t.pumpAndSettle();
  return adapter;
}

/// Scrolls the open page's list until [finder] is built and on screen.
Future<void> reveal(WidgetTester t, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    // It may be above or below: start from the top of the list, then go down until it is built.
    final list = find.byType(ListView).last;
    t.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position.jumpTo(0);
    await t.pump();
    if (finder.evaluate().isEmpty) await t.dragUntilVisible(finder, list, const Offset(0, -250));
  }
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester t, Finder finder) async {
  await reveal(t, finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

/// The text field labelled [label] (the field right under the label).
Finder fieldUnder(String label) =>
    find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first, matching: find.byType(TextField));

Future<void> enter(WidgetTester t, String label, String text) async {
  await reveal(t, find.text(label));
  await t.enterText(fieldUnder(label).first, text);
  await t.pump();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('the list shows each proposal with its status and budget, and filters by status', (t) async {
    await openProposals(t);
    expect(find.byType(ProposalsScreen), findsOneWidget);
    expect(find.text('Brand site redesign'), findsOneWidget);
    expect(find.text('BrightLabs'), findsOneWidget);
    expect(find.text('Sent'), findsWidgets);
    expect(find.text('₦900,000'), findsOneWidget);

    await t.tap(find.text('Draft'));
    await t.pumpAndSettle();
    expect(find.text('Brand site redesign'), findsNothing);
    expect(find.text('Nothing here.'), findsOneWidget);
  });

  testWidgets('detail: every section, then sent -> accepted -> a project from it', (t) async {
    final adapter = await openProposals(t);
    await t.tap(find.text('Brand site redesign'));
    await t.pumpAndSettle();
    expect(find.byType(ProposalDetailScreen), findsOneWidget);

    for (final shown in ['Summary', 'Scope of work', 'Deliverables', 'Homepage', 'Timeline', 'Investment', 'Terms', "Client's brief"]) {
      await reveal(t, find.text(shown));
    }
    await reveal(t, find.text('₦900,000'));
    expect(find.text('Declined'), findsOneWidget, reason: 'a sent proposal can be declined...');
    await t.tap(find.text('Client accepted'));
    await t.pumpAndSettle();
    expect(adapter.proposals.first['status'], 'accepted');
    expect(find.text('Client accepted'), findsNothing);

    await t.tap(find.text('Create project'));
    await t.pumpAndSettle();
    expect(adapter.requests, contains('POST /proposals/prop-1/convert'));
    expect(find.byType(ProjectDetailScreen), findsOneWidget);

    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.text('View project'), findsOneWidget, reason: 'it can only become a project once');
  });

  testWidgets('new proposal: checks, the AI draft, edits, save, then delete the draft', (t) async {
    final adapter = await openProposals(t);
    await t.tap(find.byTooltip('New proposal'));
    await t.pumpAndSettle();
    expect(find.byType(ProposalFormScreen), findsOneWidget);

    // Nothing to save yet.
    await t.tap(find.text('Save proposal'));
    await t.pumpAndSettle();
    expect(find.text('Choose a client.'), findsOneWidget);
    expect(adapter.requests, isNot(contains('POST /proposals')));

    await t.tap(find.byType(DropdownButtonFormField<String>).first); // the client picker
    await t.pumpAndSettle();
    await t.tap(find.text('BrightLabs').last);
    await t.pumpAndSettle();
    await enter(t, 'Budget (optional)', '750000');
    await enter(t, "The client's job description", 'Too short');
    await enter(t, 'Job title', 'Online shop');
    await tapVisible(t, find.text('Write it with AI').last); // the button, below the heading
    expect(find.textContaining('at least 20 characters'), findsOneWidget);
    expect(adapter.requests, isNot(contains('POST /proposals/generate')));

    await enter(t, "The client's job description", 'We sell handmade shoes and need an online shop with payments.');
    await tapVisible(t, find.text('Write it with AI').last); // the button, below the heading
    final generate = adapter.bodies['/proposals/generate']!.single;
    expect(generate['clientId'], clientId);
    expect(generate['jobTitle'], 'Online shop');
    expect(generate['budget'], 750000);
    expect(generate['tone'], 'professional');
    expect(find.textContaining('Draft written. Read it carefully'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'AI: Online shop'), findsOneWidget, reason: 'the draft fills the form');

    // Make it yours: one more deliverable, and an empty question row that should be dropped.
    await t.pump(const Duration(seconds: 5)); // let the earlier "Check the highlighted fields." message close
    await t.pumpAndSettle();
    await tapVisible(t, find.text('Add deliverable'));
    await t.enterText(find.widgetWithText(TextFormField, 'What the client will receive').last, 'Product photos');
    await tapVisible(t, find.text('Add question'));
    expect(find.widgetWithText(TextFormField, 'Something to clarify before you start'), findsOneWidget,
        reason: 'an empty question row was added');
    await t.tap(find.text('Save proposal'));
    await t.pumpAndSettle();

    final saved = adapter.bodies['/proposals']!.where((b) => b.isNotEmpty).single; // the save, not the list loads
    expect(saved['title'], 'AI: Online shop');
    expect(saved['aiGenerated'], true);
    expect(saved['budget'], 750000);
    expect(saved['deliverables'], ['AI deliverable', 'Product photos']);
    expect(saved['questions'], isEmpty);
    expect(find.text('Proposal saved as a draft.'), findsOneWidget);
    expect(find.byType(ProposalDetailScreen), findsOneWidget, reason: 'goes to the new proposal');

    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete').last); // confirm
    await t.pumpAndSettle();
    expect(adapter.proposals.where((p) => p['title'] == 'AI: Online shop'), isEmpty);
    expect(find.byType(ProposalsScreen), findsOneWidget);
  });

  testWidgets("when the server has no AI key, its message is shown and you can still write it yourself", (t) async {
    final adapter = await openProposals(t);
    adapter.aiAvailable = false;
    await t.tap(find.byTooltip('New proposal'));
    await t.pumpAndSettle();
    await enter(t, "The client's job description", 'A long enough description of the job to send.');
    await enter(t, 'Job title', 'Website');
    await tapVisible(t, find.text('Write it with AI').last); // the button, below the heading
    expect(find.textContaining('AI proposal writing is not set up yet'), findsOneWidget);
  });

  testWidgets('edit: change the title of a sent proposal', (t) async {
    final adapter = await openProposals(t);
    await t.tap(find.text('Brand site redesign'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Edit'));
    await t.pumpAndSettle();
    await reveal(t, find.widgetWithText(TextFormField, 'Brand site redesign'));
    await t.enterText(find.widgetWithText(TextFormField, 'Brand site redesign'), 'Brand site, phase 1');
    await t.tap(find.text('Save changes'));
    await t.pumpAndSettle();
    expect(adapter.bodies['/proposals/prop-1']!.where((b) => b.isNotEmpty).last['title'], 'Brand site, phase 1'); // the save, not the reloads
    expect(find.text('Brand site, phase 1'), findsWidgets, reason: 'the detail page refreshes');
  });

  testWidgets('pricing that does not match the budget is pointed out', (t) async {
    await openProposals(t);
    await t.tap(find.text('Brand site redesign'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Edit'));
    await t.pumpAndSettle();
    await enter(t, 'Budget (optional)', '1000000');
    await reveal(t, find.textContaining('not the budget of'));
    expect(find.textContaining('each line is scaled so they add up to the budget'), findsOneWidget);
  });

  test('the shared text has the parts a client reads', () {
    final p = Proposal.fromJson({
      'id': 'x', 'clientId': 'c', 'clientName': 'BrightLabs', 'status': 'draft', 'currency': 'NGN', 'budget': 900000,
      'title': 'Brand site', 'summary': 'Faster site.', 'deliverables': ['Homepage'],
      'timeline': [{'phase': 'Design', 'duration': '2 weeks', 'description': 'Wireframes'}],
      'pricing': [{'item': 'Design', 'amount': 400000}, {'item': 'Build', 'amount': 500000}],
      'questions': ['Who writes copy?'], 'terms': '50% upfront.', 'createdAt': '2026-10-01T00:00:00Z',
    });
    final text = proposalAsText(p, from: 'David Okafor');
    expect(text, startsWith('Brand site\nPrepared for BrightLabs by David Okafor'));
    expect(text, contains('• Design (2 weeks): Wireframes'));
    expect(text, contains('Total: ₦900,000'));
    expect(text, contains('TO CONFIRM BEFORE WE START\n• Who writes copy?'));
    expect(text, isNot(contains('SCOPE')), reason: 'empty sections are left out');
  });

  testWidgets('list, detail and form fit a small phone at 130% text (an overflow fails the test)', (t) async {
    await openProposals(t);
    t.view.physicalSize = smallPhone * 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    await t.tap(find.text('Brand site redesign'));
    await t.pumpAndSettle();
    await reveal(t, find.text("Client's brief"));
    await t.tap(find.byTooltip('Edit'));
    await t.pumpAndSettle();
    await reveal(t, find.text('Add price line'));
    await reveal(t, find.text('Terms'));
  });
}
