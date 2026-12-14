import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'theme.dart';

// ───────────────────────── What happens when something breaks ─────────────────────────
//
// Two kinds of failure, matching the web app's error page:
//  - A widget throws while building. Flutter puts ErrorWidget in its place, which in a
//    release build is a plain grey box. We show CrashCard instead.
//  - Code that isn't building a widget (a tap handler, a timer...) throws and nothing catches
//    it. Without a handler that is only logged; we also tell the person with a short message.

/// Rebuilds every screen from scratch (a new Navigator on the Home tab), like a page reload
/// on the web. Accounts, settings and the API client live above it and are kept.
class AppRestart extends ChangeNotifier {
  int generation = 0;

  void restart() {
    generation++;
    notifyListeners();
  }
}

/// Lets code outside the widget tree show a message (see [showUnexpectedError]).
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Call once in main(), before runApp.
void installCrashHandlers() {
  ErrorWidget.builder = (details) => CrashCard(details: details);
  PlatformDispatcher.instance.onError = handleUncaughtError;
}

/// For errors no code caught: log it, tell the person, and mark it handled.
bool handleUncaughtError(Object error, StackTrace stack) {
  debugPrint('Uncaught error: $error\n$stack');
  showUnexpectedError();
  return true; // handled: don't also report it as fatal
}

void showUnexpectedError() {
  scaffoldMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('Something went wrong. Please try again.')));
}

/// Shown in place of a widget that threw while building.
class CrashCard extends StatelessWidget {
  const CrashCard({super.key, required this.details});

  final FlutterErrorDetails details;

  /// Below this height there's no room for the full card (e.g. one broken list row).
  static const compactBelow = 220.0;

  @override
  Widget build(BuildContext context) {
    // It may be shown above MaterialApp (if that's what broke), so it brings its own
    // text direction and colours instead of relying on the theme.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxHeight < compactBelow ? const _CompactNotice() : _FullCard(details: details),
      ),
    );
  }
}

class _CompactNotice extends StatelessWidget {
  const _CompactNotice();

  @override
  Widget build(BuildContext context) {
    return const Material(
      color: AppColors.redSoft,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(LucideIcons.triangleAlert, size: 18, color: AppColors.red),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                "Couldn't show this part.",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w600, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FullCard extends StatelessWidget {
  const _FullCard({required this.details});

  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    // Not found when the crash happened above the providers: then there's nothing to restart.
    AppRestart? restart;
    try {
      restart = Provider.of<AppRestart>(context, listen: false);
    } on ProviderNotFoundException {
      restart = null;
    }

    return Material(
      color: AppColors.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.coral.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(LucideIcons.triangleAlert, color: AppColors.coral, size: 28),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Something went wrong',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.ink, fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This screen ran into a problem. Your data is safe. Head back and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 15, height: 1.4),
                  ),
                  // Debug builds also show what went wrong, like the web app in development.
                  if (kDebugMode) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        details.exceptionAsString(),
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.red, fontSize: 12, fontFamily: 'monospace'),
                      ),
                    ),
                  ],
                  if (restart != null) ...[
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: restart.restart,
                        icon: const Icon(LucideIcons.house, size: 18),
                        label: const Text('Back to home'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
