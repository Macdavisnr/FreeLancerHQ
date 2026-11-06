import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api_client.dart';
import 'core/app_state.dart';
import 'core/config.dart';
import 'core/theme.dart';
import 'core/token_storage.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/login_screen.dart';
import 'features/clients/client_api.dart';
import 'features/dashboard/dashboard_api.dart';
import 'features/expenses/expense_api.dart';
import 'features/invoices/invoice_api.dart';
import 'features/notifications/notification_api.dart';
import 'features/projects/project_api.dart';
import 'features/shell/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Build the pieces once, bottom-up: storage -> client -> repository -> controller.
  final api = ApiClient(baseUrl: apiBaseUrl, tokens: TokenStorage());
  final auth = AuthController(AuthRepository(api));
  api.onUnauthorized = auth.handleUnauthorized;
  auth.init(); // checks the saved token in the background

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(create: (_) => DataChanges()),
      ChangeNotifierProvider(create: (_) => AppSettings(api)),
      Provider.value(value: DashboardApi(api)),
      Provider.value(value: InvoiceApi(api)),
      Provider.value(value: ClientApi(api)),
      Provider.value(value: ProjectApi(api)),
      Provider.value(value: ExpenseApi(api)),
      Provider.value(value: NotificationApi(api)),
    ],
    child: const FreelanceHQApp(),
  ));
}

class FreelanceHQApp extends StatelessWidget {
  const FreelanceHQApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FreelanceHQ',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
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
