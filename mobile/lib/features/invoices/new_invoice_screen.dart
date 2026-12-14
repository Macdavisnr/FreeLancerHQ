import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../clients/client_api.dart';
import '../projects/project_api.dart';
import 'invoice_api.dart';
import 'invoice_detail_screen.dart';

/// New invoice in 3 steps: 1 Details (client, dates)  2 Items  3 Review.
class NewInvoiceScreen extends StatelessWidget {
  const NewInvoiceScreen({super.key, this.clientId});

  /// Pre-selects the client (when started from a client's page).
  final String? clientId;

  @override
  Widget build(BuildContext context) {
    final clientApi = context.read<ClientApi>();
    final projectApi = context.read<ProjectApi>();
    return AsyncBody<(List<Client>, List<Project>)>(
      load: () async {
        final r = await Future.wait([clientApi.list(), projectApi.list()]);
        return ((r[0] as List<Client>).where((c) => !c.archived).toList(), r[1] as List<Project>);
      },
      frame: detailFrame(context, 'New invoice'),
      builder: (context, data, _) => _Wizard(clients: data.$1, projects: data.$2, initialClientId: clientId),
    );
  }
}

class _ItemDraft {
  final description = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final rate = TextEditingController();

  double get qty => double.tryParse(quantity.text.replaceAll(',', '')) ?? 0;
  double get unitPrice => double.tryParse(rate.text.replaceAll(',', '')) ?? 0;
  double get amount => qty * unitPrice;

  void dispose() {
    description.dispose();
    quantity.dispose();
    rate.dispose();
  }
}

class _Wizard extends StatefulWidget {
  const _Wizard({required this.clients, required this.projects, this.initialClientId});
  final List<Client> clients;
  final List<Project> projects;
  final String? initialClientId;

  @override
  State<_Wizard> createState() => _WizardState();
}

class _WizardState extends State<_Wizard> {
  int _step = 0;
  final _detailsKey = GlobalKey<FormState>();
  final _itemsKey = GlobalKey<FormState>();

  String? _clientId;
  String? _projectId;
  DateTime _issueDate = today();
  late DateTime _dueDate;
  final _items = [_ItemDraft()];
  final _taxRate = TextEditingController(text: '0');
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  late final String _currency = context.read<AppSettings>().currency;

  @override
  void initState() {
    super.initState();
    final known = widget.clients.any((c) => c.id == widget.initialClientId);
    _clientId = known ? widget.initialClientId : null;
    _dueDate = _issueDate.add(Duration(days: context.read<AppSettings>().paymentTermsDays));
  }

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    _taxRate.dispose();
    _notes.dispose();
    super.dispose();
  }

  double get _subtotal => _items.fold(0, (sum, i) => sum + i.amount);
  double get _tax => _subtotal * (double.tryParse(_taxRate.text) ?? 0) / 100;

  void _next() {
    final form = _step == 0 ? _detailsKey : _itemsKey;
    if (_step < 2 && !(form.currentState?.validate() ?? true)) return;
    if (_step < 2) {
      FocusScope.of(context).unfocus();
      setState(() => _step++);
    } else {
      _create();
    }
  }

  void _back() {
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() => _step--);
    }
  }

  Future<void> _create() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final detail = await context.read<InvoiceApi>().create(InvoiceInput(
            clientId: _clientId!,
            projectId: _projectId,
            issueDate: _issueDate,
            dueDate: _dueDate,
            taxRate: double.tryParse(_taxRate.text) ?? 0,
            currency: _currency,
            notes: _notes.text.trim(),
            items: [
              for (final i in _items)
                NewInvoiceItem(description: i.description.text.trim(), quantity: i.qty, unitPrice: i.unitPrice),
            ],
          ));
      if (!mounted) return;
      context.read<DataChanges>().changed();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: detail.invoice.id)),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const titles = ['Details', 'Items', 'Review'];

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: detailAppBar(context, 'New invoice', actions: [
          Center(child: Text('Step ${_step + 1} of 3', style: text.titleMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w500))),
        ]),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: ProgressLine((_step + 1) / 3)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                children: [
                  Text(titles[_step], style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  switch (_step) {
                    0 => _detailsStep(),
                    1 => _itemsStep(),
                    _ => _reviewStep(),
                  },
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(children: [
          OutlinedButton(onPressed: _saving ? null : _back, child: Text(_step == 0 ? 'Cancel' : 'Back')),
          FilledButton(
            onPressed: _saving ? null : _next,
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(_step == 2 ? 'Create invoice' : 'Next'),
          ),
        ]),
      ),
    );
  }

  // ── Step 1 ──
  Widget _detailsStep() {
    final projects = widget.projects.where((p) => p.clientId == _clientId).toList();
    if (widget.clients.isEmpty) {
      return const EmptyState('Add a client first, from the Clients tab.', icon: LucideIcons.users);
    }
    return Form(
      key: _detailsKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(
            label: 'Client',
            child: DropdownButtonFormField<String>(
              initialValue: _clientId,
              isExpanded: true,
              hint: const Text('Choose a client'),
              items: [for (final c in widget.clients) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (id) => setState(() {
                _clientId = id;
                _projectId = null;
              }),
              validator: (v) => v == null ? 'Choose a client.' : null,
            ),
          ),
          if (projects.isNotEmpty)
            LabeledField(
              label: 'Project (optional)',
              child: DropdownButtonFormField<String?>(
                key: ValueKey(_clientId),
                initialValue: _projectId,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: null, child: Text('No project')),
                  for (final p in projects) DropdownMenuItem(value: p.id, child: Text(p.name)),
                ],
                onChanged: (id) => setState(() => _projectId = id),
              ),
            ),
          LabeledField(
            label: 'Issue date',
            child: DateField(value: _issueDate, onChanged: (d) => setState(() => _issueDate = d ?? _issueDate)),
          ),
          LabeledField(
            label: 'Due date',
            child: DateField(value: _dueDate, onChanged: (d) => setState(() => _dueDate = d ?? _dueDate)),
          ),
          Text('Billed in $_currency', style: const TextStyle(color: AppColors.muted)),
        ],
      ),
    );
  }

  // ── Step 2 ──
  Widget _itemsStep() {
    final text = Theme.of(context).textTheme;
    final symbol = NumberFormat.simpleCurrency(name: _currency).currencySymbol;
    final numbers = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

    return Form(
      key: _itemsKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, item) in _items.indexed) ...[
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(child: FieldLabel('Description')),
                      if (_items.length > 1)
                        IconButton(
                          tooltip: 'Remove item',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(LucideIcons.x, color: AppColors.muted),
                          onPressed: () => setState(() => _items.removeAt(n).dispose()),
                        ),
                    ],
                  ),
                  TextFormField(
                    controller: item.description,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'e.g. Brand site design'),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Every line needs a description.' : null,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FieldLabel('Qty'),
                            TextFormField(
                              controller: item.quantity,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: numbers,
                              onChanged: (_) => setState(() {}),
                              validator: (_) => item.qty <= 0 ? 'Above 0' : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FieldLabel('Rate'),
                            TextFormField(
                              controller: item.rate,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: numbers,
                              decoration: InputDecoration(prefixText: '$symbol '),
                              onChanged: (_) => setState(() {}),
                              validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a rate.' : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(money(item.amount, _currency), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          DashedBox(
            height: 64,
            onTap: () => setState(() => _items.add(_ItemDraft())),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.plus, size: 20, color: AppColors.link),
                const SizedBox(width: 6),
                Text('Add item', style: text.titleMedium?.copyWith(color: AppColors.link, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 3 ──
  Widget _reviewStep() {
    final text = Theme.of(context).textTheme;
    final client = widget.clients.firstWhere((c) => c.id == _clientId);
    final project = widget.projects.where((p) => p.id == _projectId).firstOrNull;
    final muted = text.bodyLarge?.copyWith(color: AppColors.muted);

    Widget row(String label, String value, {bool bold = false}) {
      final style = text.titleMedium?.copyWith(
        fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        color: bold ? AppColors.ink : AppColors.muted,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(label, style: style)), Text(value, style: style)]),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(client.name, style: text.titleMedium),
              if (client.email.isNotEmpty) Text(client.email, style: muted),
              if (project != null) Text('Project: ${project.name}', style: muted),
              const SizedBox(height: 8),
              Text('Issued ${longDate(_issueDate)} · due ${longDate(_dueDate)}', style: muted),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              for (final i in _items) row(i.description.text.trim(), money(i.amount, _currency)),
              const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
              row('Subtotal', money(_subtotal, _currency)),
              if (_tax > 0) row('Tax', money(_tax, _currency)),
              row('Total', money(_subtotal + _tax, _currency), bold: true),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LabeledField(
          label: 'Tax rate (%)',
          child: TextField(
            controller: _taxRate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            onChanged: (_) => setState(() {}),
          ),
        ),
        LabeledField(
          label: 'Notes (optional)',
          child: TextField(
            controller: _notes,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Payment details, thank-you note...'),
          ),
        ),
        Text('It is saved as a draft. You can send it from the next screen.', style: muted),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
      ],
    );
  }
}
