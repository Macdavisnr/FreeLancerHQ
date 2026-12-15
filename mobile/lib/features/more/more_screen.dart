import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../account/profile_screen.dart';
import '../account/settings_screen.dart';
import '../auth/account_sheet.dart';
import '../auth/auth_controller.dart';
import '../auth/face_id_offer.dart';
import '../calendar/calendar_screen.dart';
import '../documents/documents_screen.dart';
import '../expenses/expenses_screen.dart';
import '../proposals/proposals_screen.dart';
import '../reports/reports_screen.dart';

/// "More" tab: the account card, the other sections, and log out.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final user = context.watch<AuthController>().user;
    final name = user?.name ?? '';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const PageTitle('More'),
            Padding(
              padding: pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(18),
                    onTap: () => pushScreen(context, const ProfileScreen()),
                    child: Row(
                      children: [
                        AccountAvatar(name, size: 64),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                              Text(user?.email ?? '', style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _MenuGroup([
                    _MenuItem(LucideIcons.chartColumn, AppColors.green, AppColors.greenSoft, 'Reports',
                        () => pushScreen(context, const ReportsScreen())),
                    _MenuItem(LucideIcons.fileSignature, AppColors.primaryDark, AppColors.primaryTint,
                        'Proposals', () => pushScreen(context, const ProposalsScreen())),
                    _MenuItem(LucideIcons.receipt, AppColors.red, AppColors.redSoft, 'Expenses',
                        () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpensesScreen()))),
                    _MenuItem(LucideIcons.folder, AppColors.blue, AppColors.blueSoft, 'Documents',
                        () => pushScreen(context, const DocumentsScreen())),
                    _MenuItem(LucideIcons.calendarDays, AppColors.amber, AppColors.amberSoft, 'Calendar',
                        () => pushScreen(context, const CalendarScreen())),
                  ]),
                  const SizedBox(height: 16),
                  const FaceIdSwitch(), // brings its own gap below, and hides on phones without Face ID
                  _MenuGroup([
                    _MenuItem(LucideIcons.user, AppColors.primaryDark, AppColors.primaryTint, 'Profile',
                        () => pushScreen(context, const ProfileScreen())),
                    _MenuItem(LucideIcons.settings, AppColors.primaryDark, AppColors.primaryTint, 'Settings',
                        () => pushScreen(context, const SettingsScreen())),
                    _MenuItem(LucideIcons.logOut, AppColors.danger, AppColors.redSoft, 'Log out', () => logOut(context),
                        destructive: true),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem(this.icon, this.color, this.background, this.label, this.onTap, {this.destructive = false});
  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final VoidCallback onTap;
  final bool destructive; // red label, no chevron: "Log out"
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup(this.items);
  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (final item in items)
              InkWell(
                onTap: item.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: Row(
                    children: [
                      IconTile(item.icon, color: item.color, background: item.background, size: 46),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(item.label,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontSize: 17,
                                  color: item.destructive ? AppColors.danger : null,
                                )),
                      ),
                      if (!item.destructive) const Icon(LucideIcons.chevronRight, size: 20, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
