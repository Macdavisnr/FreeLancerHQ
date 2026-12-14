import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../account/profile_screen.dart';
import '../account/settings_screen.dart';
import 'auth_controller.dart';

/// What every Log out button calls: asks to confirm, then AuthController.logout()
/// shows the "Signing you out…" overlay and returns to the login screen.
Future<void> logOut(BuildContext context) async {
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
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (confirmed == true) await auth.logout();
}

/// Opened by tapping the avatar: name and email, then Profile, Settings and Log out.
Future<void> showAccountSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    // [context] (the screen underneath) outlives the sheet, so the actions use it after closing.
    builder: (sheet) => _AccountSheet(onAction: (action) {
      Navigator.pop(sheet);
      action(context);
    }),
  );
}

class _AccountSheet extends StatelessWidget {
  const _AccountSheet({required this.onAction});
  final void Function(void Function(BuildContext) action) onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final user = context.watch<AuthController>().user;
    final name = user?.name ?? '';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  AccountAvatar(name, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        Text(user?.email ?? '', style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(LucideIcons.user, color: AppColors.ink),
              title: const Text('Profile'),
              onTap: () => onAction((context) => pushScreen(context, const ProfileScreen())),
            ),
            ListTile(
              leading: const Icon(LucideIcons.settings, color: AppColors.ink),
              title: const Text('Settings'),
              onTap: () => onAction((context) => pushScreen(context, const SettingsScreen())),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(LucideIcons.logOut, color: AppColors.danger),
              title: Text('Log out', style: text.titleMedium?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w700)),
              onTap: () => onAction(logOut),
            ),
          ],
        ),
      ),
    );
  }
}
