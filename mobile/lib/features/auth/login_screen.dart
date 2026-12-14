import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';

/// Matches the mobile "Login" design: purple header, form on white.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _faceIdLoading = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // The button is disabled while loading, but the keyboard's "done" key calls this too.
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().login(_email.text.trim(), _password.text);
      // No Navigator.push needed: AuthGate in main.dart sees "signedIn" and swaps screens.
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _faceId() async {
    if (_loading || _faceIdLoading) return;
    setState(() {
      _faceIdLoading = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().loginWithFaceId();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _faceIdLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // White status-bar icons over the purple header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const _BrandPanel(), _form(context)],
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final auth = context.watch<AuthController>();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + MediaQuery.paddingOf(context).bottom),
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Email'),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(hintText: 'you@example.com'),
                validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email address.' : null,
              ),
              const SizedBox(height: 20),
              const FieldLabel('Password'),
              TextFormField(
                controller: _password,
                obscureText: !_showPassword,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  hintText: 'Enter your password',
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(_showPassword ? LucideIcons.eyeOff : LucideIcons.eye,
                        color: AppColors.muted),
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Password is required.' : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => pushScreen(context, ForgotPasswordScreen(email: _email.text)),
                  child: const Text('Forgot password?'),
                ),
              ),
              if (_error != null) ...[
                ErrorBanner(_error!),
                const SizedBox(height: 16),
              ] else
                const SizedBox(height: 8),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          ),
                          SizedBox(width: 10),
                          Text('Logging in…'),
                        ],
                      )
                    : const Text('Log in'),
              ),
              // Only once Face ID is turned on for this phone (after a password login).
              if (auth.faceIdEnabled) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _loading || _faceIdLoading ? null : _faceId,
                  icon: _faceIdLoading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                      : const Icon(LucideIcons.scanFace, size: 20),
                  label: Text('Use ${auth.biometricLabel}'),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('No account yet?', style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                  TextButton(
                    onPressed: () => pushScreen(context, const SignUpScreen()),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                    child: Text('Create one', style: text.bodyLarge?.copyWith(color: AppColors.link, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BrandMark(),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text('FreelanceHQ',
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Text(
                'Run your freelance business with confidence.',
                style: text.headlineLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Clients, invoices and payments in your pocket.',
                style: text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
