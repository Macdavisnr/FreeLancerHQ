import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../expenses/expenses_screen.dart';

/// "More" tab: the account card, the other sections, and log out.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need your email and password to log back in.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed == true) await auth.logout();
  }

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
                    onTap: () => comingSoon(context, 'Profile'),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                          child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        ),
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
                    _MenuItem(Icons.trending_up, AppColors.green, AppColors.greenSoft, 'Reports',
                        () => comingSoon(context, 'Reports')),
                    _MenuItem(Icons.receipt_long_outlined, const Color(0xFF4338CA), const Color(0xFFECEBFF),
                        'Proposals', () => comingSoon(context, 'Proposals')),
                    _MenuItem(Icons.credit_card, AppColors.red, AppColors.redSoft, 'Expenses',
                        () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpensesScreen()))),
                    _MenuItem(Icons.folder_outlined, AppColors.blue, AppColors.blueSoft, 'Documents',
                        () => comingSoon(context, 'Documents')),
                    _MenuItem(Icons.schedule, AppColors.amber, AppColors.amberSoft, 'Calendar',
                        () => comingSoon(context, 'Calendar')),
                  ]),
                  const SizedBox(height: 16),
                  _MenuGroup([
                    _MenuItem(Icons.person_outline, const Color(0xFF4338CA), const Color(0xFFECEBFF), 'Profile',
                        () => comingSoon(context, 'Profile')),
                    _MenuItem(Icons.more_horiz, const Color(0xFF4338CA), const Color(0xFFECEBFF), 'Settings',
                        () => comingSoon(context, 'Settings')),
                  ]),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => _logout(context),
                    style: TextButton.styleFrom(foregroundColor: AppColors.red),
                    child: Text('Log out', style: text.titleMedium?.copyWith(color: AppColors.red, fontWeight: FontWeight.w800)),
                  ),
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
  const _MenuItem(this.icon, this.color, this.background, this.label, this.onTap);
  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final VoidCallback onTap;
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
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 17)),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.muted),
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
