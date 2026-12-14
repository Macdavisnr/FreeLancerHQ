import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Full-screen "Signing you out…" shown above everything while logging out, so it doesn't
/// happen in a blink. Blocks touches; screen readers hear the message.
class SigningOutOverlay extends StatefulWidget {
  const SigningOutOverlay({super.key});

  static const message = 'Signing you out…';

  @override
  State<SigningOutOverlay> createState() => _SigningOutOverlayState();
}

class _SigningOutOverlayState extends State<SigningOutOverlay> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) SemanticsService.sendAnnouncement(View.of(context), SigningOutOverlay.message, TextDirection.ltr);
    });
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);

    // Sits above the Navigator (MaterialApp.builder), so it needs its own Material for text styles.
    return Material(
      type: MaterialType.transparency,
      child: AbsorbPointer(
        child: BlockSemantics(
          child: TweenAnimationBuilder<double>(
            // Reduce Motion: starts at 1, so it simply appears.
            tween: Tween(begin: still ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 200),
            curve: easeOutSoft,
            builder: (context, t, card) => Opacity(
              opacity: t,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                child: ColoredBox(
                  color: AppColors.background.withValues(alpha: 0.7),
                  child: Center(child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: card)),
                ),
              ),
            ),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.line),
                boxShadow: const [BoxShadow(color: Color(0x261A1A3A), blurRadius: 32, offset: Offset(0, 16))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 56),
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(SigningOutOverlay.message,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
