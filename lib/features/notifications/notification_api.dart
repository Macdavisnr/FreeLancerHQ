import '../../core/api_client.dart';

enum NotificationKind { invoicePaid, invoiceViewed, invoiceOverdue, weeklySummary, other }

/// Mirrors src/types/notification.ts.
class AppNotification {
  AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.link,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  /// In-app path, e.g. `/invoices/ID`
  final String? link;
  bool read;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        kind: switch (j['kind']) {
          'invoice_paid' => NotificationKind.invoicePaid,
          'invoice_viewed' => NotificationKind.invoiceViewed,
          'invoice_overdue' => NotificationKind.invoiceOverdue,
          'weekly_summary' => NotificationKind.weeklySummary,
          _ => NotificationKind.other,
        },
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        link: j['link'] as String?,
        read: j['readAt'] != null,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      );

  /// The invoice id when [link] is `/invoices/ID`.
  String? get invoiceId {
    final m = RegExp(r'^/invoices/([0-9a-fA-F-]{36})').firstMatch(link ?? '');
    return m?.group(1);
  }
}

class NotificationApi {
  NotificationApi(this._api);
  final ApiClient _api;

  Future<(List<AppNotification>, int)> list() async {
    final data = await _api.get('/notifications');
    return (
      [for (final n in data['notifications'] as List) AppNotification.fromJson(n as Map<String, dynamic>)],
      (data['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> markRead(String id) => _api.post('/notifications/$id/read');
  Future<void> markAllRead() => _api.post('/notifications/read-all');
}
