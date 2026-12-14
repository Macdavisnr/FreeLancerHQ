import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_widgets.dart';

/// Your own details and password, like the web app's /profile. Two separate forms: saving one
/// never touches the other.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: detailAppBar(context, 'Profile'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Row(
            children: [
              AccountAvatar(user?.name ?? '', size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.name ?? '', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    if ((user?.title ?? '').isNotEmpty)
                      Text(user!.title!, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SectionTitle('Personal information'),
          const _DetailsForm(),
          const SectionTitle('Password'),
          const _PasswordForm(),
        ],
      ),
    );
  }
}

class _DetailsForm extends StatefulWidget {
  const _DetailsForm();

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _user = context.read<AuthController>().user;
  late final _name = TextEditingController(text: _user?.name);
  late final _title = TextEditingController(text: _user?.title);
  late final _email = TextEditingController(text: _user?.email);
  late final _phone = TextEditingController(text: _user?.phone);
  late final _bio = TextEditingController(text: _user?.bio);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _title, _email, _phone, _bio]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthController>();
      final emailChanged = _email.text.trim().toLowerCase() != auth.user?.email;
      await auth.updateProfile(
        name: _name.text.trim(),
        title: _title.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        bio: _bio.text.trim(),
      );
      // The server stores phones in one standard form (+2348031234567): show what was saved.
      _phone.text = auth.user?.phone ?? '';
      if (mounted) {
        showMessage(context, emailChanged ? 'Profile saved. Your new email is not verified yet.' : 'Profile saved.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(
            label: 'Full name',
            child: TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              validator: (v) => (v ?? '').trim().isEmpty ? 'Name is required.' : null,
            ),
          ),
          LabeledField(
            label: 'Professional title (optional)',
            child: TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'e.g. Brand designer'),
            ),
          ),
          LabeledField(
            label: 'Email',
            child: TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              validator: (v) => (v ?? '').contains('@') && (v ?? '').contains('.') ? null : 'Enter a valid email address.',
            ),
          ),
          LabeledField(
            label: 'Phone (optional)',
            child: TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: const InputDecoration(
                hintText: '+234 803 123 4567',
                helperText: 'Start with your country code, e.g. +234 or +1.',
              ),
              // The server checks the number itself; this only catches the missing "+".
              validator: (v) {
                final phone = (v ?? '').trim();
                return phone.isEmpty || phone.startsWith('+') ? null : 'Start with your country code, e.g. +234.';
              },
            ),
          ),
          LabeledField(
            label: 'Short bio (optional)',
            child: TextFormField(controller: _bio, maxLines: 3, textCapitalization: TextCapitalization.sentences),
          ),
          if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
          BusyButton(label: 'Save profile', busyLabel: 'Saving…', busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm();

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _show = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthController>();
      final faceIdWasOn = await auth.changePassword(_current.text, _next.text);
      _current.clear();
      _next.clear();
      if (mounted) {
        showMessage(
          context,
          faceIdWasOn
              ? 'Password updated. Other devices are logged out, and ${auth.biometricLabel} was turned off: turn it back on in More.'
              : 'Password updated. Any other devices have been logged out.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final toggle = IconButton(
      tooltip: _show ? 'Hide passwords' : 'Show passwords',
      icon: Icon(_show ? LucideIcons.eyeOff : LucideIcons.eye, color: AppColors.muted),
      onPressed: () => setState(() => _show = !_show),
    );
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: 'Current password',
              child: TextFormField(
                controller: _current,
                obscureText: !_show,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(suffixIcon: toggle),
                validator: (v) => (v ?? '').isEmpty ? 'Enter your current password.' : null,
              ),
            ),
            LabeledField(
              label: 'New password',
              child: TextFormField(
                controller: _next,
                obscureText: !_show,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(hintText: 'At least 8 characters'),
                validator: (v) => (v ?? '').length < 8 ? 'New password must be at least 8 characters.' : null,
                onFieldSubmitted: (_) => _save(),
              ),
            ),
            Text(
              'Changing it logs you out on every other device.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
            BusyButton(label: 'Update password', busyLabel: 'Updating…', busy: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
