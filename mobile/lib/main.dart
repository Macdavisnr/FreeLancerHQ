import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api_client.dart';
import 'core/app_state.dart';
import 'core/config.dart';
import 'core/crash_handling.dart';
import 'core/theme.dart';
import 'core/token_storage.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/signing_out_overlay.dart';
import 'features/calendar/calendar_api.dart';
import 'features/clients/client_api.dart';
import 'features/dashboard/dashboard_api.dart';
import 'features/documents/device_files.dart';
import 'features/documents/document_api.dart';
import 'features/expenses/expense_api.dart';
import 'features/invoices/invoice_api.dart';
import 'features/notifications/notification_api.dart';
import 'features/projects/project_api.dart';
import 'features/proposals/proposal_api.dart';
import 'features/reports/report_api.dart';
import 'features/shell/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  installCrashHandlers(); // friendly screen / message instead of a grey box or silence

  // Build the pieces once, bottom-up: storage -> client -> repository -> controller.
  final api = ApiClient(baseUrl: apiBaseUrl, tokens: TokenStorage());
  final auth = AuthController(AuthRepository(api));
  api.onUnauthorized = auth.handleUnauthorized;
  auth.init(); // checks the saved token in the background

  // Forget the account's settings on logout, so the next account starts clean.
  final settings = AppSettings(api);
  auth.addListener(() {
    if (auth.status == AuthStatus.signedOut) settings.reset();
  });

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(create: (_) => DataChanges()),
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider(create: (_) => AppRestart()),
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
      Provider<DeviceFiles>.value(value: appDeviceFiles),
    ],
    child: const FreelanceHQApp(),
  ));
}

class FreelanceHQApp extends StatelessWidget {
  const FreelanceHQApp({super.key, this.googleFonts = true});

  /// False in tests, which can't download fonts.
  final bool googleFonts;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final restart = context.watch<AppRestart>();
    return MaterialApp(
      // A new key when signing in or out builds a fresh Navigator, so no screen from the
      // other side stays in the history: back / swipe-back can't return to it. The crash
      // screen's "Back to home" does the same through AppRestart.
      key: ValueKey((auth.status == AuthStatus.signedIn, restart.generation)),
      scaffoldMessengerKey: scaffoldMessengerKey,
      title: 'FreelanceHQ',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(googleFonts: googleFonts),
      // Above the Navigator, so the overlay covers every screen, dialog and sheet.
      builder: (context, child) => Stack(
        children: [child!, if (auth.signingOut) const Positioned.fill(child: SigningOutOverlay())],
      ),
      home: const AuthGate(),
    );
  }
}

/// Shows the right screen for the current auth status, and rebuilds whenever it changes.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return switch (context.watch<AuthController>().status) {
      AuthStatus.unknown => const Scaffold(body: Center(child: CircularProgressIndicator())),
      AuthStatus.signedOut => const LoginScreen(),
      AuthStatus.signedIn => const AppShell(),
    };
  }
}
