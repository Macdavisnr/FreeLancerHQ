import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../invoices/new_invoice_screen.dart';
import '../notifications/notification_api.dart';
import '../notifications/notifications_screen.dart';
import 'dashboard_api.dart';

/// "Home" tab: greeting, revenue, outstanding/expenses and what's due soon.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dashboardApi = context.read<DashboardApi>();
    final notificationApi = context.read<NotificationApi>();

    return Scaffold(
      floatingActionButton: FloatingActionButton.large(
        tooltip: 'New invoice',
        onPressed: () => pushScreen(context, const NewInvoiceScreen()),
        child: const Icon(Icons.add, size: 36),
      ),
      body: SafeArea(
        bottom: false,
        child: AsyncBody<(Dashboard, int)>(
          load: () async {
            final results = await Future.wait([dashboardApi.get(), notificationApi.list()]);
            return (results[0] as Dashboard, (results[1] as (List<AppNotification>, int)).$2);
          },
          builder: (context, data, reload) => RefreshIndicator(
            onRefresh: reload,
            child: _DashboardBody(dashboard: data.$1, unread: data.$2),
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.dashboard, required this.unread});
  final Dashboard dashboard;
  final int unread;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final currency = context.watch<AppSettings>().currency;
    final firstName = (context.watch<AuthController>().user?.name ?? '').split(' ').first;
    final change = dashboard.revenueChange;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                firstName.isEmpty ? _greeting() : '${_greeting()}, $firstName',
                style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
              ),
            ),
            const SizedBox(width: 12),
            _BellButton(unread: unread),
          ],
        ),
        const SizedBox(height: 20),
        HeroCard(
          label: 'Revenue this month',
          value: money(dashboard.revenueThisMonth, currency),
          footer: change == null
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}% vs last month',
                    style: text.labelLarge?.copyWith(
                      color: change >= 0 ? AppColors.green : AppColors.red,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        TwoUp(
          StatCard(
            icon: Icons.schedule,
            color: AppColors.amber,
            background: AppColors.amberSoft,
            label: 'Outstanding',
            value: money(dashboard.outstanding, currency),
          ),
          StatCard(
            icon: Icons.credit_card,
            color: AppColors.red,
            background: AppColors.redSoft,
            label: 'Expenses',
            value: money(dashboard.expensesThisMonth, currency),
          ),
        ),
        const SectionTitle('Due soon'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: dashboard.upcoming.isEmpty
              ? const EmptyState('Nothing due soon.', icon: Icons.event_available_outlined)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in dashboard.upcoming.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.label, style: text.titleMedium),
                            Text(
                              item.time == null ? friendlyDay(item.date) : '${friendlyDay(item.date)}, ${item.time}',
                              style: text.bodyLarge?.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.unread});
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE9EAF2)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => pushScreen(context, const NotificationsScreen()),
        child: SizedBox(
          width: 52,
          height: 52,
          child: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.primary,
            smallSize: 10,
            alignment: const AlignmentDirectional(0.45, -0.5),
            child: const Center(
              child: Icon(Icons.notifications_none_rounded, size: 28, color: AppColors.ink, semanticLabel: 'Notifications'),
            ),
          ),
        ),
      ),
    );
  }
}
