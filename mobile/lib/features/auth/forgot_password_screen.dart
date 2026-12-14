import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';
import 'auth_repository.dart';
import 'auth_widgets.dart';

enum _Step { email, verify, password }

/// "Forgot password?", the same three steps as the web app's /forgot-password:
///   1. the email          -> the API emails a 6-digit code (it answers the same for unknown emails)
///   2. the code           -> a short-lived reset token
///   3. a new password     -> saved, every other device is logged out, and we're signed in here
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.email = ''});

  /// Whatever was typed on the login screen, so it needn't be typed twice.
  final String email;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _steps = ['Email', 'Verify', 'Password'];

  final _emailForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email.trim());
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  _Step _step = _Step.email;
  CodeSent? _sent;
  String? _sentTo;
  DateTime _resendAt = clock.now();
  String? _resetToken;
  bool _busy = false;
  String? _error;
  String? _notice;

  AuthRepository get _repo => context.read<AuthController>().repo;
  String get _cleanEmail => _email.text.trim().toLowerCase();

  @override
  void dispose() {
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _goTo(_Step step) => setState(() {
        _step = step;
        _error = null;
        _notice = null;
      });

  /// STEP 1, and "Resend code" on step 2: the API's forgot endpoint is also its resend.
  Future<void> _sendCode({bool resend = false}) async {
    if (_busy) return;
    if (!resend) {
      if (!_emailForm.currentState!.validate()) return;
      if (_sent != null && _sentTo == _cleanEmail) {
        _code.clear();
        _goTo(_Step.verify);
        return;
      }
    }
    final ok = await _run(() async {
      final sent = await _repo.requestPasswordReset(_cleanEmail);
      _code.clear();
      setState(() {
        _sent = sent;
        _sentTo = _cleanEmail;
        _resendAt = clock.now().add(Duration(seconds: sent.resendInSeconds));
        _step = _Step.verify;
      });
    });
    if (ok && resend && mounted) setState(() => _notice = 'If that email has an account, a new code is on its way.');
  }

  Future<void> _verify(String code) async {
    if (_busy || code.length != CodeField.length) return;
    final ok = await _run(() async {
      final token = await _repo.verifyPasswordReset(_cleanEmail, code);
      setState(() {
        _resetToken = token;
        _step = _Step.password;
      });
    });
    if (!ok) _code.clear();
  }

  Future<void> _savePassword() async {
    if (_busy || !_passwordForm.currentState!.validate()) return;
    await _run(() => context.read<AuthController>().resetPassword(_resetToken!, _password.text, _confirm.text));
    // Signed in: AuthGate (main.dart) builds a fresh app on the dashboard.
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.email,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        _goTo(_step == _Step.password ? _Step.verify : _Step.email);
      },
      child: switch (_step) {
        _Step.email => _emailStep(),
        _Step.verify => _verifyStep(),
        _Step.password => _passwordStep(),
      },
    );
  }

  Widget _messages() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
          if (_notice != null) ...[
            Text(_notice!, style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
          ],
        ],
      );

  Widget _emailStep() {
    return AuthPage(
      title: 'Reset your password',
      subtitle: const Text("Enter your account's email and we'll send you a code to set a new password."),
      steps: _steps,
      current: 0,
      children: [
        Form(
          key: _emailForm,
          child: LabeledField(
            label: 'Email',
            child: TextFormField(
              controller: _email,
              autofocus: _email.text.isEmpty,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(hintText: 'you@example.com'),
              validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Enter a valid email address.' : null,
              onFieldSubmitted: (_) => _sendCode(),
            ),
          ),
        ),
        _messages(),
        BusyButton(label: 'Send code', busyLabel: 'Sending code…', busy: _busy, onPressed: _sendCode),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Back to log in')),
      ],
    );
  }

  Widget _verifyStep() {
    final sent = _sent!;
    return AuthPage(
      title: 'Check your email',
      // Careful wording: the API answers the same for unknown emails, so we can't say "we sent".
      subtitle: Text.rich(TextSpan(children: [
        const TextSpan(text: 'If '),
        TextSpan(text: sent.destination, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
        TextSpan(text: ' has an account, a 6-digit code is on its way. It expires in ${(sent.expiresInSeconds / 60).round()} minutes.'),
      ])),
      steps: _steps,
      current: 1,
      children: [
        if (sent.devCode != null) DevCodeNotice(sent.devCode!),
        CodeField(controller: _code, onCompleted: _verify, enabled: !_busy, hasError: _error != null),
        const SizedBox(height: 16),
        _messages(),
        BusyButton(label: 'Verify code', busyLabel: 'Verifying…', busy: _busy, onPressed: () => _verify(_code.text)),
        const SizedBox(height: 12),
        ResendCode(availableAt: _resendAt, onResend: () => _sendCode(resend: true), busy: _busy),
        TextButton(onPressed: _busy ? null : () => _goTo(_Step.email), child: const Text('Use a different email')),
      ],
    );
  }

  Widget _passwordStep() {
    return AuthPage(
      title: 'Choose a new password',
      subtitle: const Text.rich(TextSpan(children: [
        TextSpan(text: '✓ Code accepted. ', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
        TextSpan(text: 'Saving it logs you out on every other device.'),
      ])),
      steps: _steps,
      current: 2,
      children: [
        Form(
          key: _passwordForm,
          child: NewPasswordFields(password: _password, confirm: _confirm, onSubmitted: _savePassword),
        ),
        const SizedBox(height: 20),
        _messages(),
        BusyButton(label: 'Save new password', busyLabel: 'Saving…', busy: _busy, onPressed: _savePassword),
      ],
    );
  }
}
