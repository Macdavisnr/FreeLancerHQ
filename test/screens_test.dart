// Renders every screen at iPhone size against a fake API that returns the same JSON
// shapes as the real server, so parsing errors and layout overflows fail the test.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/core/api_client.dart';
import 'package:freelancehq_mobile/core/app_state.dart';
import 'package:freelancehq_mobile/core/format.dart';
import 'package:freelancehq_mobile/core/theme.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/features/auth/auth_controller.dart';
import 'package:freelancehq_mobile/features/auth/auth_repository.dart';
import 'package:freelancehq_mobile/features/auth/login_screen.dart';
import 'package:freelancehq_mobile/features/auth/user.dart';
import 'package:freelancehq_mobile/features/clients/client_api.dart';
import 'package:freelancehq_mobile/features/clients/client_detail_screen.dart';
import 'package:freelancehq_mobile/features/dashboard/dashboard_api.dart';
import 'package:freelancehq_mobile/features/expenses/expense_api.dart';
import 'package:freelancehq_mobile/features/expenses/expense_form_screen.dart';
import 'package:freelancehq_mobile/features/expenses/expenses_screen.dart';
import 'package:freelancehq_mobile/features/invoices/invoice_api.dart';
import 'package:freelancehq_mobile/features/invoices/invoice_detail_screen.dart';
import 'package:freelancehq_mobile/features/invoices/new_invoice_screen.dart';
import 'package:freelancehq_mobile/features/notifications/notification_api.dart';
import 'package:freelancehq_mobile/features/notifications/notifications_screen.dart';
import 'package:freelancehq_mobile/features/projects/project_api.dart';
import 'package:freelancehq_mobile/features/projects/project_detail_screen.dart';
import 'package:freelancehq_mobile/features/shell/app_shell.dart';
import 'package:provider/provider.dart';

const clientId = '11111111-1111-4111-8111-111111111111';
const projectId = '22222222-2222-4222-8222-222222222222';
const invoiceId = '33333333-3333-4333-8333-333333333333';

final invoiceJson = {
  'id': invoiceId, 'number': 14, 'reference': 'INV-014', 'clientId': clientId, 'clientName': 'BrightLabs',
  'clientEmail': 'team@brightlabs.io', 'projectId': projectId, 'projectName': 'Brand site',
  'issueDate': '2026-10-06', 'dueDate': '2026-12-20', 'taxRate': 0, 'subtotal': 450000, 'tax': 0, 'total': 450000,
  'paid': 0, 'balance': 450000, 'currency': 'NGN', 'baseRate': 1, 'totalBase': 450000, 'balanceBase': 450000,
  'notes': '', 'sentAt': '2026-10-06T10:00:00Z', 'createdAt': '2026-10-06T10:00:00Z', 'status': 'sent',
  'publicToken': 'abc', 'lastEmailedAt': null, 'viewedAt': null,
};
final clientJson = {
  'id': clientId, 'userId': 'u', 'name': 'BrightLabs', 'email': 'team@brightlabs.io', 'phone': '', 'company': '',
  'address': '', 'notes': '', 'archived': false, 'activeProjects': 1, 'totalBilled': 450000, 'outstanding': 450000,
  'invoiceCount': 1, 'createdAt': '2026-01-01T00:00:00Z', 'updatedAt': '2026-01-01T00:00:00Z',
};
final projectJson = {
  'id': projectId, 'clientId': clientId, 'clientName': 'BrightLabs', 'name': 'Brand site', 'description': '',
  'status': 'review', 'budget': 450000, 'startDate': null, 'deadline': '2026-10-16', 'invoiced': 450000,
  'invoiceCount': 1, 'createdAt': '2026-01-01T00:00:00Z', 'updatedAt': '2026-01-01T00:00:00Z',
};
final taskJson = [
  for (final (i, t) in ['Wireframes', 'Visual design', 'Build homepage', 'Client feedback', 'Launch'].indexed)
    {'id': '4444444$i-4444-4444-8444-444444444444', 'projectId': projectId, 'title': t, 'done': i < 3, 'dueDate': null, 'createdAt': ''},
];

/// path -> JSON body, matching the real server's responses.
Object? fakeResponse(String path) => switch (path) {
      '/api/settings' => {'settings': {'currency': 'NGN', 'paymentTermsDays': 14}, 'currencyLocked': false},
      '/api/dashboard' => {
          'revenueThisMonth': 1850000, 'revenueLastMonth': 1295000, 'outstanding': 420000, 'outstandingCount': 3,
          'activeProjects': 8, 'projectsDueThisWeek': 2, 'expensesThisMonth': 310000, 'revenueByMonth': [],
          'upcoming': [
            {'kind': 'invoice', 'label': 'Send invoice to BrightLabs', 'date': isoDate(today()), 'time': null},
            {'kind': 'event', 'label': 'Client meeting', 'date': isoDate(today().add(const Duration(days: 3))), 'time': '14:00'},
          ],
        },
      '/api/notifications' => {
          'notifications': [
            {'id': 'n1', 'kind': 'invoice_paid', 'title': 'Payment received', 'body': '₦620,000 from Lagos Fresh Foods',
             'link': '/invoices/$invoiceId', 'readAt': null, 'createdAt': DateTime.now().toUtc().toIso8601String()},
            {'id': 'n2', 'kind': 'invoice_overdue', 'title': 'INV-013 is overdue', 'body': 'Acme Ltd · due 5 Oct',
             'link': null, 'readAt': '2026-10-06T00:00:00Z', 'createdAt': '2026-10-06T09:00:00Z'},
          ],
          'unreadCount': 1,
        },
      '/api/invoices' => {
          'invoices': [invoiceJson, {...invoiceJson, 'id': 'x', 'reference': 'INV-013', 'clientName': 'Lagos Fresh Foods Limited', 'status': 'overdue'}],
          'summary': {'paidThisMonth': 0, 'outstanding': 0, 'outstandingCount': 0, 'overdue': 0, 'overdueCount': 0},
        },
      '/api/invoices/$invoiceId' => {
          'invoice': {...invoiceJson, 'paid': 100000, 'balance': 350000},
          'items': [
            {'id': 'i1', 'description': 'Brand site design', 'quantity': 1, 'unitPrice': 250000, 'amount': 250000},
            {'id': 'i2', 'description': 'Copywriting', 'quantity': 2, 'unitPrice': 25000, 'amount': 50000},
          ],
          'payments': [
            {'id': 'p1', 'invoiceId': invoiceId, 'amount': 100000, 'paidOn': '2026-10-08', 'baseAmount': 100000,
             'exchangeRate': 1, 'method': 'Bank transfer', 'note': '', 'createdAt': ''},
          ],
          'business': {'name': '', 'email': '', 'phone': '', 'address': ''},
        },
      '/api/clients' => {'clients': [clientJson, {...clientJson, 'id': 'c2', 'name': 'Kemi Interiors', 'email': 'kemi@kemiinteriors.com'}]},
      '/api/clients/$clientId' => {'client': clientJson},
      '/api/projects' => {'projects': [projectJson, {...projectJson, 'id': 'p2', 'name': 'Mobile app', 'status': 'not_started', 'deadline': null}]},
      '/api/projects/$projectId' => {'project': projectJson, 'tasks': taskJson},
      '/api/tasks' => {'tasks': taskJson},
      '/api/expenses' => {
          'expenses': [
            {'id': 'e1', 'description': 'Co-working desk', 'category': 'Workspace', 'amount': 120000, 'spentOn': '2026-10-01'},
            {'id': 'e2', 'description': 'Figma subscription', 'category': 'Software', 'amount': 24000, 'spentOn': '2026-10-03'},
          ],
          'summary': {'monthTotal': 310000, 'monthCount': 2, 'largestCategory': null},
        },
      _ => null,
    };

class FakeAdapter implements HttpClientAdapter {
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add('${options.method} ${options.path}');
    final body = fakeResponse(options.uri.path);
    return ResponseBody.fromString(
      jsonEncode(body ?? {'error': 'Not found in fake: ${options.uri.path}'}),
      body == null ? 404 : 200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget app(Widget home, {double textScale = 1}) {
  final api = ApiClient(baseUrl: 'http://test', tokens: TokenStorage(), adapter: FakeAdapter());
  final auth = AuthController(AuthRepository(api))
    ..status = AuthStatus.signedIn
    ..user = User(id: 'u', name: 'David Okafor', email: 'david@example.com', emailVerified: true, phoneVerified: false);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(create: (_) => DataChanges()),
      ChangeNotifierProvider(create: (_) => AppSettings(api)),
      Provider.value(value: DashboardApi(api)),
      Provider.value(value: InvoiceApi(api)),
      Provider.value(value: ClientApi(api)),
      Provider.value(value: ProjectApi(api)),
      Provider.value(value: ExpenseApi(api)),
      Provider.value(value: NotificationApi(api)),
    ],
    child: MaterialApp(
      theme: buildAppTheme(googleFonts: false),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

Future<void> pumpScreen(WidgetTester tester, Widget screen, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3); // iPhone 17 Pro
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app(screen, textScale: textScale));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('login', (t) async {
    await pumpScreen(t, const LoginScreen());
    expect(find.text('Use Face ID'), findsOneWidget);
  });

  testWidgets('home tab + every other tab', (t) async {
    await pumpScreen(t, const AppShell());
    expect(find.text('Good morning, David').evaluate().isNotEmpty ||
        find.textContaining('David').evaluate().isNotEmpty, isTrue);
    expect(find.text('₦1,850,000'), findsOneWidget);
    expect(find.text('+42.9% vs last month'), findsOneWidget);
    expect(find.text('Send invoice to BrightLabs'), findsOneWidget);

    for (final (tab, expected) in [('Invoices', 'INV-014'), ('Clients', 'Kemi Interiors'), ('Projects', 'Brand site'), ('More', 'Log out')]) {
      await t.tap(find.text(tab).last);
      await t.pumpAndSettle();
      expect(find.text(expected), findsWidgets, reason: tab);
      if (tab == 'Projects') expect(find.textContaining('60% done'), findsOneWidget); // 3 of 5 tasks done
    }

    await t.tap(find.text('Expenses'));
    await t.pumpAndSettle();
    expect(find.text('₦310,000'), findsOneWidget);
    expect(find.text('Workspace · 1 Oct'), findsOneWidget);
  });

  testWidgets('invoice detail + record payment sheet', (t) async {
    await pumpScreen(t, const InvoiceDetailScreen(invoiceId: invoiceId));
    expect(find.text('Balance due'), findsWidgets);
    expect(find.text('₦350,000'), findsWidgets);
    expect(find.text('2 × ₦25,000'), findsOneWidget);
    await t.tap(find.text('Record payment'));
    await t.pumpAndSettle();
    expect(find.text('Save payment'), findsOneWidget);
    expect(find.text('Paystack'), findsOneWidget);
  });

  testWidgets('new invoice wizard', (t) async {
    await pumpScreen(t, const NewInvoiceScreen(clientId: clientId));
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Step 2 of 3'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(0), 'Brand site design');
    await t.enterText(find.byType(TextFormField).at(2), '250000');
    await t.pumpAndSettle();
    await t.tap(find.text('+ Add item'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Step 2 of 3'), findsOneWidget, reason: 'empty 2nd item must block Next');
    expect(find.text('Every line needs a description.'), findsOneWidget);
  });

  testWidgets('client, project, notifications, expense form', (t) async {
    await pumpScreen(t, const ClientDetailScreen(clientId: clientId));
    expect(find.text('Billed'), findsOneWidget);
    await pumpScreen(t, const ProjectDetailScreen(projectId: projectId));
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('Client feedback'), findsOneWidget);
    await pumpScreen(t, const NotificationsScreen());
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    await pumpScreen(t, const ExpenseFormScreen());
    expect(find.text('Scan receipt'), findsOneWidget);
    await pumpScreen(t, const ExpensesScreen());
    expect(find.text('Co-working desk'), findsOneWidget);
  });

  const bigText = <String, Widget>{
    'login': LoginScreen(),
    'shell': AppShell(),
    'invoice detail': InvoiceDetailScreen(invoiceId: invoiceId),
    'new invoice': NewInvoiceScreen(clientId: clientId),
    'client detail': ClientDetailScreen(clientId: clientId),
    'project detail': ProjectDetailScreen(projectId: projectId),
    'notifications': NotificationsScreen(),
    'expenses': ExpensesScreen(),
    'expense form': ExpenseFormScreen(),
  };
  for (final MapEntry(key: name, value: screen) in bigText.entries) {
    testWidgets('130% text: $name', (t) async {
      await pumpScreen(t, screen, textScale: 1.3);
      if (screen is AppShell) {
        for (final tab in ['Invoices', 'Clients', 'Projects', 'More']) {
          await t.tap(find.text(tab).last);
          await t.pumpAndSettle();
        }
      }
    });
  }
}
