// Renders every screen at iPhone size against a fake API that returns the same JSON
// shapes as the real server, so parsing errors and layout overflows fail the test.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:intl/intl.dart';
import 'package:freelancehq_mobile/core/api_client.dart';
import 'package:freelancehq_mobile/core/app_state.dart';
import 'package:freelancehq_mobile/core/crash_handling.dart';
import 'package:freelancehq_mobile/core/format.dart';
import 'package:freelancehq_mobile/core/theme.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/core/widgets.dart';
import 'package:freelancehq_mobile/features/auth/auth_controller.dart';
import 'package:freelancehq_mobile/features/auth/auth_repository.dart';
import 'package:freelancehq_mobile/features/auth/face_id.dart';
import 'package:freelancehq_mobile/features/auth/login_screen.dart';
import 'package:freelancehq_mobile/features/auth/user.dart';
import 'package:freelancehq_mobile/features/calendar/calendar_api.dart';
import 'package:freelancehq_mobile/features/clients/client_api.dart';
import 'package:freelancehq_mobile/features/clients/client_detail_screen.dart';
import 'package:freelancehq_mobile/features/dashboard/dashboard_api.dart';
import 'package:freelancehq_mobile/features/documents/device_files.dart';
import 'package:freelancehq_mobile/features/documents/document_api.dart';
import 'package:freelancehq_mobile/features/dashboard/dashboard_screen.dart';
import 'package:freelancehq_mobile/features/expenses/expense_api.dart';
import 'package:freelancehq_mobile/features/expenses/expense_form_screen.dart';
import 'package:freelancehq_mobile/features/expenses/expenses_screen.dart';
import 'package:freelancehq_mobile/features/invoices/invoice_api.dart';
import 'package:freelancehq_mobile/features/invoices/invoice_detail_screen.dart';
import 'package:freelancehq_mobile/features/invoices/new_invoice_screen.dart';
import 'package:freelancehq_mobile/features/notifications/notification_api.dart';
import 'package:freelancehq_mobile/features/notifications/notifications_screen.dart';
import 'package:freelancehq_mobile/features/projects/project_api.dart';
import 'package:freelancehq_mobile/features/proposals/proposal_api.dart';
import 'package:freelancehq_mobile/features/reports/report_api.dart';
import 'package:freelancehq_mobile/main.dart';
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
          'activeProjects': 8, 'projectsDueThisWeek': 2, 'expensesThisMonth': 310000,
          'revenueByMonth': [
            for (final (i, amount) in [900000, 1400000, 1100000, 1600000, 1295000, 1850000].indexed)
              {'month': isoDate(DateTime(today().year, today().month - 5 + i)), 'amount': amount},
          ],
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
      '/api/reports' => {
          'revenueThisMonth': 1850000, 'revenueLastMonth': 1295000, 'expensesThisMonth': 310000, 'profitThisMonth': 1540000,
          'outstanding': 420000, 'outstandingCount': 3,
          'months': [
            for (final (i, (revenue, expenses)) in [(900000, 200000), (1400000, 250000), (1100000, 1250000), (1600000, 300000),
                (1295000, 280000), (1850000, 310000)].indexed)
              {'month': isoDate(DateTime(today().year, today().month - 5 + i)), 'revenue': revenue, 'expenses': expenses,
               'profit': revenue - expenses},
          ],
        },
      '/api/expenses' => {
          'expenses': [
            {'id': 'e1', 'description': 'Co-working desk', 'category': 'Workspace', 'amount': 120000, 'spentOn': '2026-10-01'},
            {'id': 'e2', 'description': 'Figma subscription', 'category': 'Software', 'amount': 24000, 'spentOn': '2026-10-03'},
          ],
          'summary': {'monthTotal': 310000, 'monthCount': 2, 'largestCategory': null},
        },
      _ => null,
    };

/// The fake server's answers to sign-up and password reset. The right code is always 123456.
(int, Map<String, dynamic>)? fakeAuthFlow(String path, Map body) {
  const user = {'id': 'u2', 'name': 'Ada Lovelace', 'email': 'ada@example.com', 'emailVerified': true, 'phoneVerified': false};
  const sent = {'destination': 'a***@example.com', 'expiresInSeconds': 600, 'resendInSeconds': 30, 'devCode': '123456'};
  const wrongCode = (400, {'error': 'That code is not correct. 4 attempts left.'});
  return switch (path) {
    '/api/auth/register/start' => (201, {...sent, 'signupId': 'signup-1', 'channel': 'email'}),
    '/api/auth/register/resend' => (200, {...sent, 'signupId': 'signup-1', 'channel': 'email'}),
    '/api/auth/register/verify' => body['code'] == '123456' ? (200, {'signupToken': 'signup-token'}) : wrongCode,
    '/api/auth/register/complete' => (201, {'token': 'new-token', 'user': user}),
    '/api/auth/password/forgot' => (200, sent),
    '/api/auth/password/verify' => body['code'] == '123456' ? (200, {'resetToken': 'reset-token'}) : wrongCode,
    '/api/auth/password/reset' => (200, {'token': 'reset-login-token', 'user': user}),
    _ => null,
  };
}

class FakeAdapter implements HttpClientAdapter {
  final requests = <String>[];

  /// Request bodies by path, newest last, so tests can check what was sent.
  final bodies = <String, List<Map>>{};

  /// Face ID: the one device key the fake server currently accepts (each login swaps it).
  String? validDeviceKey;
  int _deviceKeys = 0;

  /// The account's settings, as the fake server has them saved (PUT /api/settings changes them).
  final settings = <String, dynamic>{
    'businessName': 'Okafor Studio', 'businessEmail': '', 'businessPhone': '', 'businessAddress': '',
    'currency': 'NGN', 'invoicePrefix': 'INV-', 'paymentTermsDays': 14, 'invoiceNote': 'Thank you for your business.',
    'notifyInvoicePaid': true, 'notifyOverdue': true, 'notifyWeekly': true, 'notifyProduct': false,
    'remindClientsOverdue': false,
  };
  bool currencyLocked = true;

  /// Proposals on the fake server: one sent, with every section filled in.
  final proposals = <Map<String, dynamic>>[
    {
      'id': 'prop-1', 'clientId': clientId, 'clientName': 'BrightLabs', 'projectId': null, 'projectName': null,
      'status': 'sent', 'currency': 'NGN', 'budget': 900000, 'brief': 'We need a new brand site with a blog.',
      'aiGenerated': true, 'title': 'Brand site redesign', 'summary': 'A faster, clearer site.', 'scope': 'Design and build.',
      'deliverables': ['Homepage', 'Blog'],
      'timeline': [{'phase': 'Design', 'duration': '2 weeks', 'description': 'Wireframes and look'}],
      'pricing': [{'item': 'Design', 'amount': 400000}, {'item': 'Build', 'amount': 500000}],
      'questions': ['Who writes the copy?'], 'terms': '50% upfront.',
      'sentAt': '2026-10-02T09:00:00.000Z', 'respondedAt': null, 'createdAt': '2026-10-01T09:00:00.000Z',
      'updatedAt': '2026-10-02T09:00:00.000Z',
    },
  ];

  /// False = the server has no AI key (POST /api/proposals/generate answers 503).
  bool aiAvailable = true;

  Map<String, dynamic>? _proposal(String id) => proposals.where((p) => p['id'] == id).firstOrNull;

  /// The proposal routes, like server/src/routes/proposals.ts (transitions and delete rules included).
  ResponseBody? _proposals(String method, String path, Map body) {
    if (path == '/api/proposals/generate' && method == 'POST') {
      if (!aiAvailable) {
        return _json({'error': 'AI proposal writing is not set up yet. Add ANTHROPIC_API_KEY to server/.env (see .env.example), or write the proposal manually.'}, 503);
      }
      return _json({
        'proposal': {
          'title': 'AI: ${body['jobTitle']}', 'summary': 'AI summary.', 'scope': 'AI scope.',
          'deliverables': ['AI deliverable'], 'timeline': [{'phase': 'AI phase', 'duration': '1 week', 'description': ''}],
          'pricing': [{'item': 'AI fee', 'amount': body['budget'] ?? 0}], 'questions': [], 'terms': 'AI terms.',
        },
      }, 200);
    }
    if (path == '/api/proposals') {
      if (method == 'GET') return _json({'proposals': proposals}, 200);
      final created = {
        ...Map<String, dynamic>.from(body), 'id': 'prop-${proposals.length + 1}', 'clientName': 'BrightLabs',
        'projectId': null, 'projectName': null, 'status': 'draft', 'sentAt': null, 'respondedAt': null,
        'createdAt': '2026-10-05T09:00:00.000Z', 'updatedAt': '2026-10-05T09:00:00.000Z',
      };
      proposals.insert(0, created);
      return _json({'proposal': created}, 201);
    }
    final m = RegExp(r'^/api/proposals/([\w-]+)(/status|/convert)?$').firstMatch(path);
    final p = m == null ? null : _proposal(m.group(1)!);
    if (m == null) return null;
    if (p == null) return _json({'error': 'Proposal not found.'}, 404);
    switch ((method, m.group(2))) {
      case ('GET', null):
        return _json({'proposal': p}, 200);
      case ('PUT', null):
        p.addAll(Map<String, dynamic>.from(body));
        return _json({'proposal': p}, 200);
      case ('PATCH', '/status'):
        const allowed = {'draft': ['sent'], 'sent': ['accepted', 'declined', 'draft'], 'declined': ['draft'], 'accepted': <String>[]};
        if (!allowed[p['status']]!.contains(body['status'])) {
          return _json({'error': 'A ${p['status']} proposal cannot be changed to ${body['status']}.'}, 409);
        }
        p['status'] = body['status'];
        if (body['status'] == 'sent') p['sentAt'] = '2026-10-06T09:00:00.000Z';
        p['respondedAt'] = {'accepted', 'declined'}.contains(body['status']) ? '2026-10-07T09:00:00.000Z' : null;
        return _json({'proposal': p}, 200);
      case ('DELETE', null):
        if (p['status'] != 'draft' && p['status'] != 'declined') {
          return _json({'error': 'Only draft or declined proposals can be deleted.'}, 409);
        }
        proposals.remove(p);
        return ResponseBody.fromString('', 204);
      case ('POST', '/convert'):
        p['projectId'] = projectId;
        p['projectName'] = p['title'];
        return _json({'proposal': p, 'projectId': projectId}, 201);
    }
    return null;
  }

  /// Your own events on the fake server: one meeting today at 14:00, linked to BrightLabs.
  final events = <Map<String, dynamic>>[
    {'id': 'ev-1', 'title': 'Kick-off call', 'date': isoDate(today()), 'time': '14:00', 'clientId': clientId,
     'projectId': projectId, 'notes': 'Zoom link in the email.'},
  ];

  /// Makes the next GET /api/calendar fail like a dropped connection would.
  bool failNextCalendarLoad = false;

  /// While true, each GET /api/calendar waits until the test completes its entry in [heldCalendar],
  /// so tests can see the screen mid-load and answer requests out of order.
  bool holdCalendar = false;
  final heldCalendar = <Completer<void>>[];

  /// The from / to of every GET /api/calendar, to check which weeks were asked for.
  final calendarRanges = <(String, String)>[];

  /// The calendar routes, like server/src/routes/calendar.ts: today has a task, an invoice and a
  /// completed project's deadline next to the events.
  ResponseBody? _calendar(String method, String path, Map<String, dynamic> query, Map body) {
    if (path == '/api/calendar' && method == 'GET') {
      if (failNextCalendarLoad) {
        failNextCalendarLoad = false;
        return _json({'error': 'Cannot reach the server. Check your internet connection.'}, 503);
      }
      final from = query['from'] as String, to = query['to'] as String;
      calendarRanges.add((from, to));
      if (DateTime.parse(to).difference(DateTime.parse(from)).inDays > 62) {
        return _json({'error': 'Ask for at most 62 days at a time.'}, 400);
      }
      bool inRange(String d) => d.compareTo(from) >= 0 && d.compareTo(to) <= 0;
      final day = isoDate(today());
      final items = [
        for (final e in events)
          {'kind': 'event', 'id': e['id'], 'date': e['date'], 'time': e['time'], 'title': e['title'],
           'subtitle': e['clientId'] == clientId ? 'BrightLabs' : '', 'link': null, 'done': false},
        {'kind': 'task', 'id': 'task-1', 'date': day, 'time': null, 'title': 'Send wireframes', 'subtitle': 'Brand site',
         'link': '/projects/$projectId', 'done': false},
        {'kind': 'invoice_due', 'id': invoiceId, 'date': day, 'time': null, 'title': 'INV-014', 'subtitle': 'BrightLabs',
         'link': '/invoices/$invoiceId', 'done': true},
        {'kind': 'project_deadline', 'id': projectId, 'date': day, 'time': null, 'title': 'Brand site',
         'subtitle': 'BrightLabs', 'link': '/projects/$projectId', 'done': false},
      ].where((i) => inRange(i['date'] as String)).toList()
        // Like the server: by date, all-day items first, then time, kind and title.
        ..sort((a, b) => [
              (a['date'] as String).compareTo(b['date'] as String),
              (a['time'] == null ? '' : a['time'] as String).compareTo(b['time'] == null ? '' : b['time'] as String),
              (a['kind'] as String).compareTo(b['kind'] as String),
              (a['title'] as String).compareTo(b['title'] as String),
            ].firstWhere((c) => c != 0, orElse: () => 0));
      return _json({'items': items, 'events': events.where((e) => inRange(e['date'] as String)).toList()}, 200);
    }
    if (!path.startsWith('/api/events')) return null;
    if (method == 'POST' || method == 'PUT') {
      if ((body['title'] as String? ?? '').trim().isEmpty) return _json({'error': 'Give the event a title.'}, 400);
      final time = body['time'] as String?;
      if (time != null && !RegExp(r'^\d{2}:\d{2}$').hasMatch(time)) return _json({'error': 'Enter a valid time.'}, 400);
    }
    if (path == '/api/events' && method == 'POST') {
      final created = {...Map<String, dynamic>.from(body), 'id': 'ev-${events.length + 1}'};
      events.add(created);
      return _json({'event': created}, 201);
    }
    final id = path.split('/').last;
    final index = events.indexWhere((e) => e['id'] == id);
    if (index < 0) return _json({'error': 'Event not found.'}, 404);
    if (method == 'PUT') {
      events[index] = {...Map<String, dynamic>.from(body), 'id': id};
      return _json({'event': events[index]}, 200);
    }
    if (method == 'DELETE') {
      events.removeAt(index);
      return ResponseBody.fromString('', 204);
    }
    return null;
  }

  /// Documents on the fake server: a contract filed under the Brand site project, and an unfiled sheet.
  final documents = <Map<String, dynamic>>[
    {'id': 'doc-1', 'name': 'Contract.pdf', 'mimeType': 'application/pdf', 'size': 245760,
     'createdAt': '2026-10-02T09:00:00.000Z', 'clientId': clientId, 'clientName': 'BrightLabs',
     'projectId': projectId, 'projectName': 'Brand site'},
    {'id': 'doc-2', 'name': 'Budget.xlsx', 'mimeType': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
     'size': 18000, 'createdAt': '2026-10-01T09:00:00.000Z', 'clientId': null, 'clientName': null,
     'projectId': null, 'projectName': null},
  ];

  /// Bytes "in storage" by key, the upload tickets handed out, and the headers each file PUT came with.
  final stored = <String, List<int>>{};
  final _tickets = <String, (String, String)>{}; // put token -> (key, content type)
  final filePutHeaders = <Map<String, dynamic>>[];

  /// Makes the next upload to storage fail (the step between the two API calls).
  bool failNextFilePut = false;

  static const _types = {
    'pdf': 'application/pdf', 'png': 'image/png', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'txt': 'text/plain',
    'csv': 'text/csv', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'zip': 'application/zip',
  };

  /// The document routes and the local-disk storage links, like server/src/routes/documents.ts
  /// and files.ts (types, size limit, links, "did the upload arrive?").
  Future<ResponseBody?> _documents(RequestOptions options, Stream<Uint8List>? requestStream, Map body) async {
    final method = options.method, path = options.uri.path;
    if (path.startsWith('/api/files/put-') && method == 'PUT') {
      filePutHeaders.add(Map.of(options.headers));
      if (failNextFilePut) {
        failNextFilePut = false;
        return ResponseBody.fromString('<Error>InternalError</Error>', 500);
      }
      final ticket = _tickets[path.split('/').last];
      if (ticket == null) return _json({'error': 'This upload link is invalid or has expired.'}, 403);
      if (options.contentType != ticket.$2) return _json({'error': 'Wrong Content-Type for this upload link.'}, 403);
      stored[ticket.$1] = await requestStream!.expand((chunk) => chunk).toList();
      return ResponseBody.fromString('', 200);
    }
    if (path.startsWith('/api/files/get-') && method == 'GET') {
      final doc = documents.where((d) => d['id'] == path.split('get-').last).firstOrNull;
      final bytes = doc == null ? null : (stored[doc['id']] ?? utf8.encode('bytes of ${doc['name']}'));
      if (bytes == null) return _json({'error': 'This file is missing from storage.'}, 404);
      return ResponseBody(Stream.value(Uint8List.fromList(bytes)), 200);
    }
    if (!path.startsWith('/api/documents')) return null;
    Map<String, dynamic>? linkError() {
      final project = body['projectId'], client = body['clientId'];
      if (project != null && project != projectId && project != 'p2') return {'error': 'Choose one of your projects.'};
      if (client != null && client != clientId && client != 'c2') return {'error': 'Choose one of your clients.'};
      return null;
    }

    if (path == '/api/documents' && method == 'GET') {
      final q = options.queryParameters;
      return _json({
        'documents': documents
            .where((d) => (q['clientId'] == null || d['clientId'] == q['clientId']) &&
                (q['projectId'] == null || d['projectId'] == q['projectId']))
            .toList(),
      }, 200);
    }
    if (path == '/api/documents/uploads' && method == 'POST') {
      final name = body['name'] as String;
      final type = _types[name.split('.').last.toLowerCase()];
      if (type == null) {
        return _json({'error': 'That type of file is not supported. Use PDF, images, Office documents, text/CSV or ZIP.'}, 415);
      }
      if (body['size'] == 0) return _json({'error': 'That file is empty.'}, 400);
      if ((body['size'] as int) > 10 * 1024 * 1024) return _json({'error': 'Files can be at most 10 MB.'}, 413);
      if (linkError() != null) return _json(linkError()!, 400);
      final token = 'put-${_tickets.length + 1}';
      final key = 'u/key-${_tickets.length + 1}';
      _tickets[token] = (key, type);
      // Like the local-disk driver: a path on the API's own address, not a full URL.
      return _json({'key': key, 'contentType': type, 'uploadUrl': '/api/files/$token'}, 200);
    }
    if (path == '/api/documents' && method == 'POST') {
      final key = body['key'] as String;
      final bytes = stored[key];
      if (bytes == null) return _json({'error': 'The upload did not arrive. Please try again.'}, 400);
      if (linkError() != null) return _json(linkError()!, 400);
      final name = body['name'] as String;
      final project = body['projectId'] as String?;
      final client = project != null ? clientId : body['clientId'] as String?; // a project files under its client
      final doc = {
        'id': 'doc-${documents.length + 1}', 'name': name, 'mimeType': _types[name.split('.').last.toLowerCase()],
        'size': bytes.length, 'createdAt': DateTime.now().toUtc().toIso8601String(), 'clientId': client,
        'clientName': client == null ? null : 'BrightLabs', 'projectId': project,
        'projectName': project == null ? null : 'Brand site',
      };
      documents.insert(0, doc);
      stored[doc['id'] as String] = bytes;
      return _json({'document': doc}, 201);
    }
    final parts = path.split('/'); // ['', 'api', 'documents', id, ('link')]
    final doc = documents.where((d) => d['id'] == parts[3]).firstOrNull;
    if (doc == null) return _json({'error': 'Document not found.'}, 404);
    if (parts.length == 5 && parts[4] == 'link' && method == 'GET') {
      linkRequests.add(options.queryParameters['inline'] == '1');
      return _json({'url': '/api/files/get-${doc['id']}'}, 200);
    }
    if (method == 'DELETE') {
      documents.remove(doc);
      return ResponseBody.fromString('', 204);
    }
    return null;
  }

  /// For each GET /api/documents/:id/link: was it asked for to view (inline)?
  final linkRequests = <bool>[];

  /// Makes the next GET /api/settings fail like a dropped connection would.
  bool failNextSettingsLoad = false;

  ResponseBody _json(Object body, int status) => ResponseBody.fromString(jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add('${options.method} ${options.path}');
    final body = options.data is Map ? options.data as Map : const {};
    (bodies[options.path] ??= []).add(body);
    final proposal = _proposals(options.method, options.uri.path, body);
    if (proposal != null) return proposal;
    if (holdCalendar && options.uri.path == '/api/calendar') {
      final gate = Completer<void>();
      heldCalendar.add(gate);
      await gate.future;
    }
    final document = await _documents(options, requestStream, body);
    if (document != null) return document;
    final calendar = _calendar(options.method, options.uri.path, options.queryParameters, body);
    if (calendar != null) return calendar;
    switch ((options.method, options.uri.path)) {
      case ('GET', '/api/settings') when failNextSettingsLoad:
        failNextSettingsLoad = false;
        return _json({'error': 'Cannot reach the server. Check your internet connection.'}, 503);
      case ('GET', '/api/settings'):
        return _json({'settings': settings, 'currencyLocked': currencyLocked}, 200);
      case ('PUT', '/api/settings'):
        if (currencyLocked && body['currency'] != settings['currency']) {
          return _json({'error': 'Your account currency cannot be changed once you have invoices, payments, expenses or projects.'}, 409);
        }
        settings.addAll(Map<String, dynamic>.from(body));
        return _json({'settings': settings, 'currencyLocked': currencyLocked}, 200);
      case ('PUT', '/api/profile'):
        // Like the server: a phone needs its country code, and is saved without spaces.
        final phone = (body['phone'] as String).replaceAll(' ', '');
        if (phone.isNotEmpty && !RegExp(r'^\+\d{8,15}$').hasMatch(phone)) {
          return _json({'error': 'Enter a valid phone number with its country code, e.g. +1 415 555 0132.'}, 400);
        }
        return _json({
          'user': {...Map<String, dynamic>.from(body), 'id': 'u', 'phone': phone,
                   'emailVerified': body['email'] == 'david@example.com', 'phoneVerified': false},
        }, 200);
      case ('PUT', '/api/profile/password'):
        return body['currentPassword'] == 'right'
            ? _json({'token': 'changed-password-token'}, 200)
            : _json({'error': 'Your current password is incorrect.'}, 400);
      case ('POST', '/api/auth/devices'):
        validDeviceKey = 'key-${++_deviceKeys}';
        return _json({'deviceId': 'dev-1', 'deviceKey': validDeviceKey}, 201);
      case ('POST', '/api/auth/device-login'):
        if (body['deviceKey'] != validDeviceKey) {
          validDeviceKey = null;
          return _json({'error': 'Face ID sign-in has expired. Log in with your password to turn it on again.'}, 401);
        }
        validDeviceKey = 'key-${++_deviceKeys}';
        return _json({
          'token': 'face-token',
          'user': {'id': 'u', 'name': 'David Okafor', 'email': 'david@example.com'},
          'deviceKey': validDeviceKey,
        }, 200);
      case ('DELETE', '/api/auth/devices/dev-1'):
        validDeviceKey = null;
        return ResponseBody.fromString('', 204);
    }
    final auth = fakeAuthFlow(options.uri.path, body);
    if (auth != null) {
      return ResponseBody.fromString(jsonEncode(auth.$2), auth.$1,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
    }
    if (options.uri.path == '/api/auth/login') {
      // The password "right" logs in; anything else gets the server's 401.
      final ok = (options.data as Map)['password'] == 'right';
      return ResponseBody.fromString(
        jsonEncode(ok
            ? {'token': 'test-token', 'user': {'id': 'u', 'name': 'David Okafor', 'email': 'david@example.com'}}
            : {'error': 'Incorrect email or password.'}),
        ok ? 200 : 401,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
      );
    }
    final response = fakeResponse(options.uri.path);
    return ResponseBody.fromString(
      jsonEncode(response ?? {'error': 'Not found in fake: ${options.uri.path}'}),
      response == null ? 404 : 200,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Stands in for the photo library, the Files app, the in-app viewer and the share sheet.
class FakeDeviceFiles extends DeviceFiles {
  List<XFile> photos = [];
  List<XFile> files = [];
  final viewed = <Uri>[];
  final shared = <(List<int>, String)>[];

  @override
  Future<List<XFile>> pickPhotos() async => photos;
  @override
  Future<List<XFile>> pickFiles() async => files;
  @override
  Future<bool> view(Uri url) async {
    viewed.add(url);
    return true;
  }

  @override
  Future<void> share(BuildContext context, List<int> bytes, Document doc) async => shared.add((bytes, doc.name));
}

/// The fake phone side of the screens pumped last (a fresh one each time).
FakeDeviceFiles deviceFiles = FakeDeviceFiles();

Widget app(Widget home, {double textScale = 1, bool animations = false}) {
  deviceFiles = FakeDeviceFiles();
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
      Provider.value(value: ProposalApi(api)),
      Provider.value(value: ReportApi(api)),
      Provider.value(value: CalendarApi(api)),
      Provider.value(value: DocumentApi(api)),
      Provider<DeviceFiles>.value(value: deviceFiles),
    ],
    child: MaterialApp(
      theme: buildAppTheme(googleFonts: false),
      builder: (context, child) => MediaQuery(
        // Reduce Motion by default: the dashboard's drifting blobs loop forever, so pumpAndSettle would never settle.
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: !animations),
        child: child!,
      ),
      home: home,
    ),
  );
}

/// The real app (AuthGate, sign-out overlay, navigation reset) against the fake API.
Future<(AuthController, FakeAdapter)> pumpRealApp(WidgetTester tester, {required bool signedIn, Biometrics? biometrics}) async {
  tester.view.physicalSize = iPhone * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // Reduce Motion, set the way the OS does it, so the dashboard's endless blobs stay still.
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

  final adapter = FakeAdapter();
  deviceFiles = FakeDeviceFiles();
  final tokens = TokenStorage();
  if (signedIn) await tokens.write('test-token');
  final api = ApiClient(baseUrl: 'http://test', tokens: tokens, adapter: adapter);
  final auth = AuthController(AuthRepository(api), biometrics: biometrics)
    ..status = signedIn ? AuthStatus.signedIn : AuthStatus.signedOut;
  if (biometrics != null) await auth.loadFaceId();
  if (signedIn) auth.user = User(id: 'u', name: 'David Okafor', email: 'david@example.com', emailVerified: true, phoneVerified: false);
  await tester.pumpWidget(MultiProvider(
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
      Provider.value(value: ProposalApi(api)),
      Provider.value(value: ReportApi(api)),
      Provider.value(value: CalendarApi(api)),
      Provider.value(value: DocumentApi(api)),
      Provider<DeviceFiles>.value(value: deviceFiles),
      ChangeNotifierProvider(create: (_) => AppRestart()),
    ],
    child: const FreelanceHQApp(googleFonts: false),
  ));
  await tester.pumpAndSettle();
  return (auth, adapter);
}

const iPhone = Size(393, 852); // iPhone 17 Pro
const smallPhone = Size(360, 640); // small Android

Future<void> pumpScreen(WidgetTester tester, Widget screen, {double textScale = 1, Size size = iPhone}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app(screen, textScale: textScale));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('login', (t) async {
    await pumpScreen(t, const LoginScreen());
    expect(find.text('No account yet?'), findsOneWidget);
  });

  testWidgets('home tab + every other tab', (t) async {
    await pumpScreen(t, const AppShell());
    expect(find.text('Good morning, David').evaluate().isNotEmpty ||
        find.textContaining('David').evaluate().isNotEmpty, isTrue);
    expect(find.text('₦1,850,000'), findsOneWidget);
    expect(find.text('+42.9% vs last month'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Send invoice to BrightLabs'), 300);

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

  testWidgets('dashboard: numbers count up, then the chart and its pill', (t) async {
    t.view.physicalSize = iPhone * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(const DashboardScreen(), animations: true));
    // The background loops forever, so step the clock instead of pumpAndSettle.
    await t.pump(); // data arrives
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('₦1,850,000'), findsNothing, reason: 'still counting up');
    await t.pump(const Duration(seconds: 2));
    expect(find.text('₦1,850,000'), findsOneWidget);
    expect(find.text('8'), findsOneWidget); // active projects
    expect(find.text('3 unpaid invoices'), findsOneWidget);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await t.pump(const Duration(seconds: 1));
    final lastMonth = DateFormat('MMM').format(DateTime(today().year, today().month - 1));
    expect(find.text('▲ +42.9% vs $lastMonth'), findsOneWidget);
    expect(find.text('Client meeting'), findsOneWidget);
    await t.pumpWidget(const SizedBox()); // dispose, stopping the loops
  });

  testWidgets('dashboard fits a small phone at 130% text', (t) async {
    await pumpScreen(t, const DashboardScreen(), textScale: 1.3, size: smallPhone);
    expect(find.text('New invoice'), findsOneWidget);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -1500));
    await t.pumpAndSettle();
    expect(find.text('Send invoice to BrightLabs'), findsOneWidget);
  });

  testWidgets('login: spinner for at least 0.7s; a wrong password errors after it; no double send', (t) async {
    final (auth, adapter) = await pumpRealApp(t, signedIn: false);
    await t.enterText(find.byType(TextFormField).at(0), 'david@example.com');
    await t.enterText(find.byType(TextFormField).at(1), 'wrong');
    await t.tap(find.text('Log in'));
    await t.pump();
    expect(find.text('Logging in…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 650));
    expect(find.text('Logging in…'), findsOneWidget, reason: 'still within the 0.7s minimum');
    expect(find.text('Incorrect email or password.'), findsNothing);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Incorrect email or password.'), findsOneWidget);

    await t.enterText(find.byType(TextFormField).at(1), 'right');
    await t.tap(find.text('Log in'));
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.done); // keyboard "done" while already logging in
    await t.pump(const Duration(milliseconds: 750));
    await t.pumpAndSettle();
    expect(adapter.requests.where((r) => r == 'POST /auth/login'), hasLength(2), reason: 'one wrong + one right');
    expect(auth.status, AuthStatus.signedIn);
    expect(find.text('New invoice'), findsOneWidget); // the dashboard
    await t.binding.handlePopRoute(); // Android back: Home closes the app (AppShell) rather than going back
    await t.pumpAndSettle();
    expect(find.text('No account yet?'), findsNothing, reason: 'login is not in the history');
  });

  for (final entry in ['More tab', 'account sheet']) {
    testWidgets('logout from the $entry: overlay for ~0.9s, then login with no way back', (t) async {
      final (auth, _) = await pumpRealApp(t, signedIn: true);
      if (entry == 'More tab') {
        await t.tap(find.text('More').last);
      } else {
        await t.tap(find.byTooltip('Account'));
      }
      await t.pumpAndSettle();
      await t.tap(find.text('Log out'));
      await t.pumpAndSettle();
      await t.tap(find.text('Log out').last); // confirm in the dialog
      await t.pump();
      expect(find.text('Signing you out…'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 850));
      expect(find.text('Signing you out…'), findsOneWidget, reason: 'still within the 0.9s minimum');
      await t.pump(const Duration(milliseconds: 100));
      await t.pumpAndSettle();
      expect(find.text('Signing you out…'), findsNothing);
      expect(find.text('No account yet?'), findsOneWidget); // the login screen
      expect(auth.user, isNull);
      expect(await t.binding.handlePopRoute(), isFalse, reason: 'no signed-in screen left behind login');
      expect(find.text('No account yet?'), findsOneWidget);
      // Like killing and reopening the app: a fresh read of the Keychain finds no token.
      expect(await TokenStorage().read(), isNull);
    });
  }

  testWidgets('opening a full screen over the tabs: no clash between their "+" buttons', (t) async {
    await pumpRealApp(t, signedIn: true);
    // Every tab stays alive, so this route holds all four "+" buttons; shared hero tags made
    // Flutter throw "multiple heroes that share the same tag" on every full-screen push.
    pushScreen(t.element(find.byType(AppShell)), const Scaffold(body: Text('Full screen')));
    await t.pumpAndSettle();
    expect(find.text('Full screen'), findsOneWidget);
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
    await t.tap(find.text('Add item'));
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
