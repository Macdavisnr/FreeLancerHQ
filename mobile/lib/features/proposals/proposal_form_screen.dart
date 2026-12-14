import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/app_state.dart';
import '../../core/currencies.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../clients/client_api.dart';
import 'proposal_api.dart';
import 'proposal_detail_screen.dart';

/// New proposal, or edit [proposal]: describe the job, optionally let the AI draft it, then
/// make it yours. Same three parts as the web app's proposal form.
class ProposalFormScreen extends StatelessWidget {
  const ProposalFormScreen({super.key, this.proposal});
  final Proposal? proposal;

  @override
  Widget build(BuildContext context) {
    final title = proposal == null ? 'New proposal' : 'Edit proposal';
    return AsyncBody<List<Client>>(
      load: context.read<ClientApi>().list,
      frame: detailFrame(context, title),
      builder: (context, clients, _) => _ProposalForm(proposal: proposal, clients: clients, title: title),
    );
  }
}

class _ProposalForm extends StatefulWidget {
  const _ProposalForm({required this.proposal, required this.clients, required this.title});
  final Proposal? proposal;
  final List<Client> clients;
  final String title;

  @override
  State<_ProposalForm> createState() => _ProposalFormState();
}

class _ProposalFormState extends State<_ProposalForm> {
  final _formKey = GlobalKey<FormState>();
  late String? _clientId = widget.proposal?.clientId;
  late String _currency = widget.proposal?.currency ?? context.read<AppSettings>().currency;
  late final _budget = TextEditingController(
      text: (widget.proposal?.budget ?? 0) > 0 ? _plain(widget.proposal!.budget) : '');
  late final _brief = TextEditingController(text: widget.proposal?.brief);
  late bool _aiGenerated = widget.proposal?.aiGenerated ?? false;

  /// A working copy: the fields below write into it as you type.
  late ProposalContent _content = _copy(widget.proposal?.content ?? ProposalContent());

  /// Bumped when the AI replaces the content, so every field starts again from the new text.
  int _version = 0;

  // "Write it with AI"
  final _jobTitle = TextEditingController();
  final _timelineHint = TextEditingController();
  final _requirements = TextEditingController();
  ProposalTone _tone = ProposalTone.professional;
  bool _generating = false;
  String? _aiError;
  bool _aiDone = false;

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_budget, _brief, _jobTitle, _timelineHint, _requirements]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
  static ProposalContent _copy(ProposalContent c) => ProposalContent.fromJson(c.toJson());
  double? get _budgetValue => double.tryParse(_budget.text.trim().replaceAll(',', ''));

  bool get _hasContent =>
      _content.title.trim().isNotEmpty || _content.summary.trim().isNotEmpty || _content.scope.trim().isNotEmpty;

  Future<void> _generate() async {
    setState(() => _aiError = null);
    if (_jobTitle.text.trim().isEmpty) {
      setState(() => _aiError = 'Enter the job title.');
      return;
    }
    if (_brief.text.trim().length < 20) {
      setState(() => _aiError = 'Describe the job in a little more detail (at least 20 characters) under "The job".');
      return;
    }
    if (_hasContent) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Replace your text?'),
          content: const Text('The AI will write a new draft over what you have now.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Replace')),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() {
      _generating = true;
      _aiDone = false;
    });
    try {
      final draft = await context.read<ProposalApi>().generate(
            clientId: _clientId,
            jobTitle: _jobTitle.text.trim(),
            description: _brief.text.trim(),
            requirements: _requirements.text.trim(),
            budget: _budgetValue,
            currency: _currency,
            timelineHint: _timelineHint.text.trim(),
            tone: _tone,
          );
      if (!mounted) return;
      setState(() {
        _content = draft;
        _aiGenerated = true;
        _aiDone = true;
        _version++;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _aiError = e.message);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      showMessage(context, 'Check the highlighted fields.');
      return;
    }
    final c = _copy(_content)
      ..deliverables = _content.deliverables.map((d) => d.trim()).where((d) => d.isNotEmpty).toList()
      ..questions = _content.questions.map((q) => q.trim()).where((q) => q.isNotEmpty).toList()
      ..timeline = _content.timeline.where((t) => '${t.phase}${t.duration}${t.description}'.trim().isNotEmpty).toList()
      ..pricing = _content.pricing.where((p) => p.item.trim().isNotEmpty || p.amount > 0).toList();
    final input = ProposalInput(
      clientId: _clientId!,
      currency: _currency,
      budget: _budgetValue ?? 0,
      brief: _brief.text.trim(),
      aiGenerated: _aiGenerated,
      content: c,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = context.read<ProposalApi>();
      final existing = widget.proposal;
      final saved = existing == null ? await api.create(input) : await api.update(existing.id, input);
      if (!mounted) return;
      context.read<DataChanges>().changed();
      if (existing == null) {
        // New: go to the proposal itself, so back from there returns to the list.
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ProposalDetailScreen(proposalId: saved.id)));
      } else {
        Navigator.pop(context);
      }
      showMessage(context, existing == null ? 'Proposal saved as a draft.' : 'Proposal saved.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: AppColors.muted, height: 1.4);
    final currencies = [
      ...accountCurrencies,
      if (!accountCurrencies.any((c) => c.$1 == _currency)) (_currency, _currency),
    ];
    final v = _version;

    return Scaffold(
      appBar: detailAppBar(context, widget.title),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            // ───────────── The job ─────────────
            const SectionTitle('The job'),
            if (widget.clients.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text('Add a client first (Clients tab): every proposal is for one of your clients.', style: muted),
              ),
            LabeledField(
              label: 'Client',
              child: DropdownButtonFormField<String>(
                initialValue: widget.clients.any((c) => c.id == _clientId) ? _clientId : null,
                isExpanded: true,
                hint: const Text('Choose a client'),
                items: [
                  for (final c in widget.clients) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) => setState(() => _clientId = id),
                validator: (id) => id == null ? 'Choose a client.' : null,
              ),
            ),
            LabeledField(
              label: 'Currency',
              child: DropdownButtonFormField<String>(
                initialValue: _currency,
                isExpanded: true,
                menuMaxHeight: 420,
                items: [
                  for (final (code, name) in currencies)
                    DropdownMenuItem(value: code, child: Text(name == code ? code : '$name ($code)', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (c) => setState(() => _currency = c ?? _currency),
              ),
            ),
            LabeledField(
              label: 'Budget (optional)',
              child: TextFormField(
                controller: _budget,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(hintText: 'e.g. 500000', suffixText: _currency),
                validator: (s) {
                  final raw = (s ?? '').trim();
                  return raw.isEmpty || _budgetValue != null ? null : 'Budget must be a number.';
                },
                onChanged: (_) => setState(() {}), // the price total compares against it
              ),
            ),
            LabeledField(
              label: "The client's job description",
              child: TextFormField(
                controller: _brief,
                maxLines: 6,
                minLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Paste the job post or describe what the client needs…'),
              ),
            ),

            // ───────────── Write it with AI ─────────────
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primarySoft),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.sparkles, color: AppColors.primaryDark, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text('Write it with AI',
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Uses the job description above. You review everything before it is saved.', style: muted),
                  const SizedBox(height: 14),
                  LabeledField(
                    label: 'Job title',
                    child: TextField(
                      controller: _jobTitle,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'e.g. E-commerce website', fillColor: AppColors.surface),
                    ),
                  ),
                  LabeledField(
                    label: 'When you can deliver (optional)',
                    child: TextField(
                      controller: _timelineHint,
                      decoration: const InputDecoration(hintText: 'e.g. 6 weeks', fillColor: AppColors.surface),
                    ),
                  ),
                  LabeledField(
                    label: 'Key requirements (optional)',
                    child: TextField(
                      controller: _requirements,
                      decoration: const InputDecoration(hintText: 'e.g. Payments, admin dashboard', fillColor: AppColors.surface),
                    ),
                  ),
                  LabeledField(
                    label: 'Tone',
                    child: DropdownButtonFormField<ProposalTone>(
                      initialValue: _tone,
                      isExpanded: true,
                      decoration: const InputDecoration(fillColor: AppColors.surface),
                      items: [for (final t in ProposalTone.values) DropdownMenuItem(value: t, child: Text(t.label))],
                      onChanged: (t) => setState(() => _tone = t ?? _tone),
                    ),
                  ),
                  if (_aiError != null) ...[ErrorBanner(_aiError!), const SizedBox(height: 12)],
                  if (_aiDone) ...[
                    Text(
                      'Draft written. Read it carefully and edit anything that is not right before you save. '
                      'The AI does not know your real experience, so add your own details.',
                      style: text.bodyMedium?.copyWith(color: AppColors.green, fontWeight: FontWeight.w600, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    onPressed: _generating ? null : _generate,
                    icon: _generating
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(LucideIcons.sparkles, size: 18),
                    label: Text(_generating ? 'Writing your draft…' : 'Write it with AI'),
                  ),
                ],
              ),
            ),

            // ───────────── The proposal ─────────────
            const SectionTitle('The proposal'),
            LabeledField(
              label: 'Title',
              child: TextFormField(
                key: ValueKey('title-$v'),
                initialValue: _content.title,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (s) => _content.title = s,
                validator: (s) => (s ?? '').trim().isEmpty ? 'Give the proposal a title.' : null,
              ),
            ),
            LabeledField(
              label: 'Summary',
              child: TextFormField(
                key: ValueKey('summary-$v'),
                initialValue: _content.summary,
                maxLines: 5,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (s) => _content.summary = s,
              ),
            ),
            LabeledField(
              label: 'Scope of work',
              child: TextFormField(
                key: ValueKey('scope-$v'),
                initialValue: _content.scope,
                maxLines: 6,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (s) => _content.scope = s,
              ),
            ),
            _TextList(
              key: ValueKey('deliverables-$v'),
              label: 'Deliverables',
              items: _content.deliverables,
              hint: 'What the client will receive',
              addLabel: 'Add deliverable',
            ),
            _TimelineEditor(key: ValueKey('timeline-$v'), phases: _content.timeline),
            _PricingEditor(
              key: ValueKey('pricing-$v'),
              lines: _content.pricing,
              currency: _currency,
              budget: _budgetValue ?? 0,
            ),
            _TextList(
              key: ValueKey('questions-$v'),
              label: 'Questions for the client',
              items: _content.questions,
              hint: 'Something to clarify before you start',
              addLabel: 'Add question',
            ),
            LabeledField(
              label: 'Terms',
              child: TextFormField(
                key: ValueKey('terms-$v'),
                initialValue: _content.terms,
                maxLines: 4,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (s) => _content.terms = s,
              ),
            ),
            if (_error != null) ErrorBanner(_error!),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(children: [
        FilledButton(
          onPressed: _saving || widget.clients.isEmpty ? null : _save,
          child: _saving
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(widget.proposal == null ? 'Save proposal' : 'Save changes'),
        ),
      ]),
    );
  }
}

/// A list of one-line texts (deliverables, questions) with remove buttons and an "Add" row.
class _TextList extends StatefulWidget {
  const _TextList({super.key, required this.label, required this.items, required this.hint, required this.addLabel});
  final String label;
  final List<String> items;
  final String hint;
  final String addLabel;

  @override
  State<_TextList> createState() => _TextListState();
}

class _TextListState extends State<_TextList> {
  // One key per row, so removing a row keeps the right text in the others.
  late final _keys = [for (var i = 0; i < widget.items.length; i++) UniqueKey()];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(widget.label),
          for (var i = 0; i < widget.items.length; i++)
            Padding(
              key: _keys[i],
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: widget.items[i],
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(hintText: widget.hint),
                      onChanged: (s) => widget.items[i] = s,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(LucideIcons.x, color: AppColors.muted),
                    onPressed: () => setState(() {
                      widget.items.removeAt(i);
                      _keys.removeAt(i);
                    }),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                widget.items.add('');
                _keys.add(UniqueKey());
              }),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(widget.addLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineEditor extends StatefulWidget {
  const _TimelineEditor({super.key, required this.phases});
  final List<TimelinePhase> phases;

  @override
  State<_TimelineEditor> createState() => _TimelineEditorState();
}

class _TimelineEditorState extends State<_TimelineEditor> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Timeline'),
          for (final (i, t) in widget.phases.indexed)
            Container(
              key: ObjectKey(t),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
              decoration: BoxDecoration(border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        TextFormField(
                          initialValue: t.phase,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(hintText: 'Phase ${i + 1}, e.g. Design'),
                          onChanged: (s) => t.phase = s,
                          validator: (s) => (s ?? '').trim().isEmpty && '${t.duration}${t.description}'.trim().isNotEmpty
                              ? 'Every timeline phase needs a name.'
                              : null,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          initialValue: t.duration,
                          decoration: const InputDecoration(hintText: 'Duration, e.g. 2 weeks'),
                          onChanged: (s) => t.duration = s,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          initialValue: t.description,
                          maxLines: 2,
                          minLines: 1,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(hintText: 'What happens'),
                          onChanged: (s) => t.description = s,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove phase',
                    icon: const Icon(LucideIcons.x, color: AppColors.muted),
                    onPressed: () => setState(() => widget.phases.remove(t)),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => widget.phases.add(TimelinePhase())),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('Add phase'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PricingEditor extends StatefulWidget {
  const _PricingEditor({super.key, required this.lines, required this.currency, required this.budget});
  final List<PriceLine> lines;
  final String currency;
  final double budget;

  @override
  State<_PricingEditor> createState() => _PricingEditorState();
}

class _PricingEditorState extends State<_PricingEditor> {
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = widget.lines.fold<double>(0, (sum, p) => sum + p.amount);
    final mismatch = widget.budget > 0 && widget.lines.isNotEmpty && (total - widget.budget).abs() >= 0.005;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Pricing'),
          for (final line in widget.lines)
            Padding(
              key: ObjectKey(line),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      initialValue: line.item,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Item'),
                      onChanged: (s) => line.item = s,
                      validator: (s) => (s ?? '').trim().isEmpty && line.amount > 0 ? 'Describe this line.' : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      initialValue: line.amount > 0 ? _ProposalFormState._plain(line.amount) : '',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                      decoration: const InputDecoration(hintText: 'Amount'),
                      onChanged: (s) => setState(() => line.amount = double.tryParse(s) ?? 0),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove price line',
                    icon: const Icon(LucideIcons.x, color: AppColors.muted),
                    onPressed: () => setState(() => widget.lines.remove(line)),
                  ),
                ],
              ),
            ),
          // Wrap, not Row: a large total in a long currency moves under the button instead of overflowing.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              TextButton.icon(
                onPressed: () => setState(() => widget.lines.add(PriceLine())),
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('Add price line'),
              ),
              if (widget.lines.isNotEmpty)
                Text('Total ${money(total, widget.currency)}', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          if (mismatch)
            Text(
              "These add up to ${money(total, widget.currency)}, not the budget of ${money(widget.budget, widget.currency)}. "
              'When you save, each line is scaled so they add up to the budget.',
              style: text.bodyMedium?.copyWith(color: AppColors.amber, height: 1.4),
            ),
        ],
      ),
    );
  }
}
