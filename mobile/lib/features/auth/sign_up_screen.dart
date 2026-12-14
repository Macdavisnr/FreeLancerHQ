import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/currencies.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';
import 'auth_repository.dart';
import 'auth_widgets.dart';

enum _Step { details, verify, password }

/// Create an account, the same three steps as the web app's /register:
///   1. name, email, account currency  -> the API emails a 6-digit code
///   2. the code                        -> a short-lived "verified" token
///   3. a password                      -> the account exists and we're signed in
///
/// Sign-up by SMS (the web's optional phone number) isn't on mobile yet: email only.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  static const _steps = ['Details', 'Verify', 'Password'];

  final _detailsForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _currency = guessCurrency();

  _Step _step = _Step.details;
  CodeSent? _sent;
  String? _sentFor; // the details the current code was sent for (see _sendCode)
  DateTime _resendAt = clock.now();
  String? _signupToken;
  bool _busy = false;
  String? _error;
  String? _notice;

  AuthRepository get _repo => context.read<AuthController>().repo;

  @override
  void dispose() {
    for (final c in [_name, _email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Runs one step with the shared busy / error handling. Returns true if it worked.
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

  // STEP 1
  Future<void> _sendCode() async {
    if (_busy || !_detailsForm.currentState!.validate()) return;
    final key = '${_name.text.trim()}|${_email.text.trim().toLowerCase()}|$_currency';
    // Came back to look, changed nothing: keep the code that's already on its way.
    if (_sent != null && _sentFor == key) {
      _code.clear();
      _goTo(_Step.verify);
      return;
    }
    await _run(() async {
      final sent = await _repo.startSignup(name: _name.text.trim(), email: _email.text.trim(), currency: _currency);
      _code.clear();
      setState(() {
        _sent = sent;
        _sentFor = key;
        _signupToken = null;
        _resendAt = clock.now().add(Duration(seconds: sent.resendInSeconds));
        _step = _Step.verify;
      });
    });
  }

  // STEP 2
  Future<void> _verify(String code) async {
    if (_busy || code.length != CodeField.length) return;
    final ok = await _run(() async {
      final token = await _repo.verifySignup(_sent!.signupId!, code);
      setState(() {
        _signupToken = token;
        _step = _Step.password;
      });
    });
    if (!ok) _code.clear();
  }

  Future<void> _resend() async {
    final ok = await _run(() async {
      final sent = await _repo.resendSignupCode(_sent!.signupId!);
      setState(() {
        _sent = sent;
        _resendAt = clock.now().add(Duration(seconds: sent.resendInSeconds));
      });
    });
    if (ok && mounted) {
      _code.clear();
      setState(() => _notice = 'A new code has been sent.');
    }
  }

  // STEP 3
  Future<void> _createAccount() async {
    if (_busy || !_passwordForm.currentState!.validate()) return;
    await _run(() => context.read<AuthController>().completeSignup(_signupToken!, _password.text, _confirm.text));
    // Signed in: AuthGate (main.dart) builds a fresh app on the dashboard; this screen goes with it.
  }

  @override
  Widget build(BuildContext context) {
    // Back steps back through the flow rather than leaving it, like the web's "Change my details".
    return PopScope(
      canPop: _step == _Step.details,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        _goTo(_step == _Step.password ? _Step.verify : _Step.details);
      },
      child: switch (_step) {
        _Step.details => _detailsStep(context),
        _Step.verify => _verifyStep(context),
        _Step.password => _passwordStep(context),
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

  Widget _detailsStep(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AuthPage(
      title: 'Create your account',
      subtitle: const Text('Clients, invoices and payments in your pocket. It takes a minute.'),
      steps: _steps,
      current: 0,
      children: [
        Form(
          key: _detailsForm,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledField(
                  label: 'Full name',
                  child: TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(hintText: 'David Okafor'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required.' : null,
                  ),
                ),
                LabeledField(
                  label: 'Email',
                  child: TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(hintText: 'you@example.com'),
                    validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Enter a valid email address.' : null,
                  ),
                ),
                LabeledField(
                  label: 'Account currency',
                  child: DropdownButtonFormField<String>(
                    initialValue: _currency,
                    isExpanded: true,
                    menuMaxHeight: 420,
                    items: [
                      for (final (code, name) in accountCurrencies)
                        DropdownMenuItem(value: code, child: Text('$name ($code)', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _currency = v ?? _currency),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Text(
                    'The currency you get paid and report in. Clients can still pay in theirs, and it is converted '
                    'for you. It cannot be changed once you start adding invoices.',
                    style: text.bodyMedium?.copyWith(color: AppColors.muted, height: 1.4),
                  ),
                ),
                _messages(),
                BusyButton(label: 'Send verification code', busyLabel: 'Sending code…', busy: _busy, onPressed: _sendCode),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Already have an account?', style: text.bodyLarge?.copyWith(color: AppColors.muted)),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
              child: Text('Log in', style: text.bodyLarge?.copyWith(color: AppColors.link, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _verifyStep(BuildContext context) {
    final sent = _sent!;
    return AuthPage(
      title: 'Verify your email',
      subtitle: Text.rich(TextSpan(children: [
        const TextSpan(text: 'We sent a 6-digit code to '),
        TextSpan(text: sent.destination, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
        TextSpan(text: '. It expires in ${(sent.expiresInSeconds / 60).round()} minutes.'),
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
        ResendCode(availableAt: _resendAt, onResend: _resend, busy: _busy),
        TextButton(onPressed: _busy ? null : () => _goTo(_Step.details), child: const Text('Change my details')),
      ],
    );
  }

  Widget _passwordStep(BuildContext context) {
    return AuthPage(
      title: 'Create your password',
      subtitle: Text.rich(TextSpan(children: [
        const TextSpan(text: '✓ Email verified. ', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
        TextSpan(text: 'Last step: choose a password for ${_email.text.trim()}.'),
      ])),
      steps: _steps,
      current: 2,
      children: [
        Form(
          key: _passwordForm,
          child: NewPasswordFields(password: _password, confirm: _confirm, onSubmitted: _createAccount),
        ),
        const SizedBox(height: 20),
        _messages(),
        BusyButton(label: 'Create account', busyLabel: 'Creating account…', busy: _busy, onPressed: _createAccount),
      ],
    );
  }
}
