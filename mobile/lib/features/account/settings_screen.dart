import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/app_state.dart';
import '../../core/currencies.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Business details, invoice defaults and email notifications, like the web app's /settings.
/// Connecting Paystack stays on the web: it means pasting a secret API key.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

const _paymentTerms = <(int, String)>[
  (0, 'Due on receipt'),
  (7, 'Due in 7 days'),
  (14, 'Due in 14 days'),
  (30, 'Due in 30 days'),
  (60, 'Due in 60 days'),
];

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  AccountSettings? _settings;
  bool _currencyLocked = false;
  Object? _loadError;
  bool _saving = false;
  String? _error;

  final _businessName = TextEditingController();
  final _businessEmail = TextEditingController();
  final _businessPhone = TextEditingController();
  final _businessAddress = TextEditingController();
  final _invoicePrefix = TextEditingController();
  final _invoiceNote = TextEditingController();

  List<TextEditingController> get _controllers =>
      [_businessName, _businessEmail, _businessPhone, _businessAddress, _invoicePrefix, _invoiceNote];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final (settings, locked) = await context.read<AppSettings>().fetchAll();
      if (mounted) _show(settings, locked);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  void _show(AccountSettings s, bool locked) {
    _businessName.text = s.businessName;
    _businessEmail.text = s.businessEmail;
    _businessPhone.text = s.businessPhone;
    _businessAddress.text = s.businessAddress;
    _invoicePrefix.text = s.invoicePrefix;
    _invoiceNote.text = s.invoiceNote;
    setState(() {
      _settings = s;
      _currencyLocked = locked;
    });
  }

  Future<void> _save() async {
    final s = _settings;
    if (s == null || _saving || !_formKey.currentState!.validate()) return;
    s
      ..businessName = _businessName.text.trim()
      ..businessEmail = _businessEmail.text.trim()
      ..businessPhone = _businessPhone.text.trim()
      ..businessAddress = _businessAddress.text.trim()
      ..invoicePrefix = _invoicePrefix.text.trim()
      ..invoiceNote = _invoiceNote.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final (saved, locked) = await context.read<AppSettings>().save(s);
      if (!mounted) return;
      _show(saved, locked);
      context.read<DataChanges>().changed(); // amounts elsewhere may now use a new currency
      showMessage(context, 'Settings saved.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      showMessage(context, e.message); // the banner is at the end of a long page
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    return Scaffold(
      appBar: detailAppBar(context, 'Settings'),
      body: s == null
          ? (_loadError == null
              ? const Center(child: CircularProgressIndicator())
              : ErrorRetry(message: _loadError is ApiException ? '$_loadError' : 'Could not load your settings.', onRetry: _load))
          : _form(context, s),
      bottomNavigationBar: s == null
          ? null
          : BottomActionBar(children: [
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Save settings'),
              ),
            ]),
    );
  }

  Widget _form(BuildContext context, AccountSettings s) {
    final muted = Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted, height: 1.4);
    // The saved currency may not be in the sign-up list (the web offers every ISO code): keep it selectable.
    final currencies = [
      ...accountCurrencies,
      if (!accountCurrencies.any((c) => c.$1 == s.currency)) (s.currency, s.currency),
    ];
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SectionTitle('Business details'),
          Text('Shown on your invoices and proposals.', style: muted),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Business name (optional)',
            child: TextFormField(controller: _businessName, textCapitalization: TextCapitalization.words),
          ),
          LabeledField(
            label: 'Business email (optional)',
            child: TextFormField(
              controller: _businessEmail,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              validator: (v) {
                final email = (v ?? '').trim();
                return email.isEmpty || (email.contains('@') && email.contains('.')) ? null : 'Enter a valid business email.';
              },
            ),
          ),
          LabeledField(
            label: 'Business phone (optional)',
            child: TextFormField(controller: _businessPhone, keyboardType: TextInputType.phone),
          ),
          LabeledField(
            label: 'Address (optional)',
            child: TextFormField(controller: _businessAddress, maxLines: 2, textCapitalization: TextCapitalization.words),
          ),
          LabeledField(
            label: 'Account currency',
            child: DropdownButtonFormField<String>(
              initialValue: s.currency,
              isExpanded: true,
              menuMaxHeight: 420,
              items: [
                for (final (code, name) in currencies)
                  DropdownMenuItem(value: code, child: Text(name == code ? code : '$name ($code)', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: _currencyLocked ? null : (v) => setState(() => s.currency = v ?? s.currency),
            ),
          ),
          Text(
            _currencyLocked
                ? 'Locked: your dashboard, reports, expenses and budgets are in this currency, so it cannot change once you have invoices, payments, expenses or projects.'
                : 'Your dashboard, reports, expenses and project budgets use this currency. You can still invoice clients in any currency. It locks once you add invoices, payments, expenses or projects.',
            style: muted,
          ),
          const SectionTitle('Invoice defaults'),
          Text('Applied to every new invoice.', style: muted),
          const SizedBox(height: 16),
          LabeledField(
            label: 'Invoice prefix',
            child: TextFormField(
              controller: _invoicePrefix,
              autocorrect: false,
              maxLength: 10,
              decoration: const InputDecoration(counterText: ''),
              validator: (v) {
                final prefix = (v ?? '').trim();
                if (prefix.isEmpty) return 'Invoice prefix is required.';
                if (!RegExp(r'^[A-Za-z0-9\-_.]+$').hasMatch(prefix)) return 'Use only letters, numbers, - _ and .';
                return null;
              },
            ),
          ),
          LabeledField(
            label: 'Payment terms',
            child: DropdownButtonFormField<int>(
              initialValue: _paymentTerms.any((t) => t.$1 == s.paymentTermsDays) ? s.paymentTermsDays : null,
              isExpanded: true,
              hint: Text('${s.paymentTermsDays} days'),
              items: [for (final (days, label) in _paymentTerms) DropdownMenuItem(value: days, child: Text(label))],
              onChanged: (v) => setState(() => s.paymentTermsDays = v ?? s.paymentTermsDays),
            ),
          ),
          LabeledField(
            label: 'Default invoice note',
            child: TextFormField(controller: _invoiceNote, maxLines: 3, textCapitalization: TextCapitalization.sentences),
          ),
          Text('A new prefix only applies to invoices you create from now on. Existing invoices keep their number.',
              style: muted),
          const SectionTitle('Notifications'),
          Text(
            'Choose what is emailed. Everything also appears under the bell. Overdue reminders go out 1, 7, 14 and 30 days after the due date.',
            style: muted,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                _toggle('Email me when an invoice is paid', s.notifyInvoicePaid, (v) => s.notifyInvoicePaid = v),
                _toggle('Remind me about overdue invoices', s.notifyOverdue, (v) => s.notifyOverdue = v),
                _toggle('Weekly business summary', s.notifyWeekly, (v) => s.notifyWeekly = v),
                _toggle('Email my clients a polite reminder when their invoice is overdue', s.remindClientsOverdue,
                    (v) => s.remindClientsOverdue = v),
                _toggle('Product updates', s.notifyProduct, (v) => s.notifyProduct = v),
              ],
            ),
          ),
          const SectionTitle('Online payments'),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconTile(LucideIcons.creditCard, color: AppColors.blue, background: AppColors.blueSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Connect Paystack on the FreelanceHQ website, under Settings. It needs your secret API key, '
                    'which is safer to paste on a computer. Once connected, clients can pay from the invoice links you share here.',
                    style: muted,
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[const SizedBox(height: 16), ErrorBanner(_error!)],
        ],
      ),
    );
  }

  Widget _toggle(String label, bool value, void Function(bool) set) => SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged: (v) => setState(() => set(v)),
      );
}
