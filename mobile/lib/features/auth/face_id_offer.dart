import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';

/// After a password login, sign-up or reset: "Use Face ID next time?", once per phone.
/// AppShell calls this when it first appears.
Future<void> maybeOfferFaceId(BuildContext context) async {
  final auth = context.read<AuthController>();
  if (!auth.offerFaceId) return;
  await auth.faceIdOfferAnswered(); // either answer counts: don't ask again
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => const _FaceIdOffer(),
  );
}

class _FaceIdOffer extends StatefulWidget {
  const _FaceIdOffer();

  @override
  State<_FaceIdOffer> createState() => _FaceIdOfferState();
}

class _FaceIdOfferState extends State<_FaceIdOffer> {
  bool _busy = false;

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    final auth = context.read<AuthController>();
    try {
      if (await auth.enableFaceId() && mounted) {
        Navigator.of(context).pop();
        showMessage(context, '${auth.biometricLabel} is on. Use it next time you log in.');
      }
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = context.read<AuthController>().biometricLabel;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(18)),
                child: const Icon(LucideIcons.scanFace, size: 32, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Log in faster with $label?',
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Next time, skip the password: look at your phone and you\'re in. You can turn it off in More.',
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _busy ? null : _turnOn, child: Text('Turn on $label')),
            const SizedBox(height: 8),
            TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Not now')),
          ],
        ),
      ),
    );
  }
}

/// The on/off row in More. Hidden when the phone has no Face ID / Touch ID / fingerprint set up.
class FaceIdSwitch extends StatefulWidget {
  const FaceIdSwitch({super.key});

  @override
  State<FaceIdSwitch> createState() => _FaceIdSwitchState();
}

class _FaceIdSwitchState extends State<FaceIdSwitch> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    final auth = context.read<AuthController>();
    setState(() => _busy = true);
    try {
      if (on) {
        await auth.enableFaceId();
      } else {
        await auth.disableFaceId();
      }
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.biometricsAvailable) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          secondary: const IconTile(
            LucideIcons.scanFace,
            color: AppColors.primaryDark,
            background: AppColors.primaryTint,
          ),
          title: Text('Log in with ${auth.biometricLabel}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('On this phone only'),
          value: auth.faceIdEnabled,
          onChanged: _busy ? null : _toggle,
        ),
      ),
    );
  }
}
