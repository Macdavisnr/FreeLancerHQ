import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../invoices/invoice_detail_screen.dart';
import 'notification_api.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<NotificationApi>();

    return AsyncBody<(List<AppNotification>, int)>(
      load: api.list,
      frame: detailFrame(context, 'Notifications'),
      builder: (context, data, reload) {
        final (items, unread) = data;
        bool isToday(AppNotification n) => daysFromToday(n.createdAt) == 0;
        final todayItems = items.where(isToday).toList();
        final earlier = items.where((n) => !isToday(n)).toList();

        return Scaffold(
          appBar: detailAppBar(context, 'Notifications', actions: [
            if (unread > 0)
              TextButton(
                onPressed: () async {
                  try {
                    await api.markAllRead();
                    if (context.mounted) context.read<DataChanges>().changed();
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
                child: const Text('Mark all read'),
              ),
          ]),
          body: RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                if (items.isEmpty) const EmptyState("You're all caught up.", icon: Icons.notifications_none),
                if (todayItems.isNotEmpty) ...[
                  const _GroupLabel('Today'),
                  for (final n in todayItems) _NotificationCard(n),
                ],
                if (earlier.isNotEmpty) ...[
                  const _GroupLabel('Earlier'),
                  for (final n in earlier) _NotificationCard(n),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Text(text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700)),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard(this.n);
  final AppNotification n;

  (IconData, Color, Color) get _style => switch (n.kind) {
        NotificationKind.invoicePaid => (Icons.trending_up, AppColors.green, AppColors.greenSoft),
        NotificationKind.invoiceOverdue => (Icons.schedule, AppColors.red, AppColors.redSoft),
        NotificationKind.invoiceViewed => (Icons.receipt_long_outlined, const Color(0xFF4338CA), const Color(0xFFECEBFF)),
        NotificationKind.weeklySummary => (Icons.insights_outlined, AppColors.amber, AppColors.amberSoft),
        NotificationKind.other => (Icons.notifications_none, AppColors.blue, AppColors.blueSoft),
      };

  Future<void> _open(BuildContext context) async {
    final api = context.read<NotificationApi>();
    final changes = context.read<DataChanges>();
    if (!n.read) {
      api.markRead(n.id).then((_) => changes.changed(), onError: (_) {});
    }
    final invoiceId = n.invoiceId;
    if (invoiceId != null) await pushScreen(context, InvoiceDetailScreen(invoiceId: invoiceId));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (icon, color, background) = _style;
    final subtitle = [if (n.body.isNotEmpty) n.body, timeAgo(n.createdAt)].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => _open(context),
        child: Row(
          children: [
            IconTile(icon, color: color, background: background, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.title, style: text.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            if (!n.read) ...[
              const SizedBox(width: 12),
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
