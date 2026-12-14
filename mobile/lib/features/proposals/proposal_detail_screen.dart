import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../projects/project_detail_screen.dart';
import 'proposal_api.dart';
import 'proposal_form_screen.dart';

class ProposalDetailScreen extends StatelessWidget {
  const ProposalDetailScreen({super.key, required this.proposalId});
  final String proposalId;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ProposalApi>();
    return AsyncBody<Proposal>(
      load: () => api.get(proposalId),
      frame: detailFrame(context, 'Proposal'),
      builder: (context, proposal, reload) => _ProposalView(proposal: proposal, reload: reload),
    );
  }
}

class _ProposalView extends StatefulWidget {
  const _ProposalView({required this.proposal, required this.reload});
  final Proposal proposal;
  final Future<void> Function() reload;

  @override
  State<_ProposalView> createState() => _ProposalViewState();
}

class _ProposalViewState extends State<_ProposalView> {
  bool _busy = false;

  Proposal get _p => widget.proposal;

  /// Runs one action with a spinner on the buttons, then refreshes every screen showing proposals.
  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      context.read<DataChanges>().changed();
      if (done.isNotEmpty) showMessage(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _status(ProposalStatus status, String done) =>
      _run(() => context.read<ProposalApi>().setStatus(_p.id, status), done);

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this proposal?'),
        content: Text('"${_p.title}" will be removed for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final navigator = Navigator.of(context);
    await _run(() => context.read<ProposalApi>().delete(_p.id), 'Proposal deleted.');
    if (mounted) navigator.pop();
  }

  Future<void> _createProject() async {
    String? projectId;
    await _run(() async => projectId = await context.read<ProposalApi>().convertToProject(_p.id),
        'Project created. Its tasks come from the deliverables.');
    if (projectId != null && mounted) pushScreen(context, ProjectDetailScreen(projectId: projectId!));
  }

  /// The mobile version of the web's "Download PDF": the proposal as text, to any app.
  Future<void> _share() async {
    final box = context.findRenderObject() as RenderBox?;
    final from = context.read<AuthController>().user?.name ?? '';
    await SharePlus.instance.share(ShareParams(
      text: proposalAsText(_p, from: from),
      subject: _p.title,
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final c = p.content;
    final text = Theme.of(context).textTheme;
    final muted = text.bodyLarge?.copyWith(color: AppColors.muted, height: 1.45);
    final body = text.bodyLarge?.copyWith(height: 1.45);

    return Scaffold(
      appBar: detailAppBar(context, 'Proposal', actions: [
        IconButton(tooltip: 'Share', icon: const Icon(LucideIcons.share2), onPressed: _share),
        if (p.status.editable)
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(LucideIcons.pencil),
            onPressed: () => pushScreen(context, ProposalFormScreen(proposal: p)),
          ),
      ]),
      body: RefreshIndicator(
        onRefresh: widget.reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(c.title, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                ),
                const SizedBox(width: 8),
                StatusBadge(p.status.label, color: p.status.color, background: p.status.background),
              ],
            ),
            const SizedBox(height: 6),
            Text('For ${p.clientName}', style: muted),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                children: [
                  _Detail('Budget', p.budget > 0 ? money(p.budget, p.currency) : '—'),
                  _Detail('Created', longDate(p.createdAt)),
                  if (p.sentAt != null) _Detail('Sent', longDate(p.sentAt!)),
                  if (p.respondedAt != null)
                    _Detail(p.status == ProposalStatus.accepted ? 'Accepted' : 'Declined', longDate(p.respondedAt!)),
                  if (p.projectName != null) _Detail('Project', p.projectName!),
                  if (p.aiGenerated) const _Detail('Written with', 'AI, then edited by you'),
                ],
              ),
            ),
            if (p.status == ProposalStatus.draft)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('To send it, tap Share to send it to ${p.clientName} (email, WhatsApp...), then mark it as sent.',
                    style: text.bodyMedium?.copyWith(color: AppColors.muted)),
              ),
            if (c.summary.isNotEmpty) ...[const SectionTitle('Summary'), Text(c.summary, style: body)],
            if (c.scope.isNotEmpty) ...[const SectionTitle('Scope of work'), Text(c.scope, style: body)],
            if (c.deliverables.isNotEmpty) ...[
              const SectionTitle('Deliverables'),
              for (final d in c.deliverables) _Bullet(d, style: body),
            ],
            if (c.timeline.isNotEmpty) ...[
              const SectionTitle('Timeline'),
              for (final t in c.timeline)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(t.phase, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                          if (t.duration.isNotEmpty) Text(t.duration, style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                        ],
                      ),
                      if (t.description.isNotEmpty) Text(t.description, style: muted),
                    ],
                  ),
                ),
            ],
            if (c.pricing.isNotEmpty) ...[
              const SectionTitle('Investment'),
              AppCard(
                child: Column(
                  children: [
                    for (final line in c.pricing) _Detail(line.item, money(line.amount, p.currency)),
                    const Divider(height: 20),
                    _Detail('Total', money(c.pricingTotal, p.currency), bold: true),
                  ],
                ),
              ),
            ],
            if (c.questions.isNotEmpty) ...[
              const SectionTitle('To confirm before we start'),
              for (final q in c.questions) _Bullet(q, style: body),
            ],
            if (c.terms.isNotEmpty) ...[const SectionTitle('Terms'), Text(c.terms, style: body)],
            if (p.brief.isNotEmpty) ...[const SectionTitle("Client's brief"), Text(p.brief, style: muted)],
          ],
        ),
      ),
      bottomNavigationBar: _actions(),
    );
  }

  Widget? _actions() {
    final p = _p;
    Widget danger(String label, VoidCallback onPressed) => OutlinedButton(
          onPressed: _busy ? null : onPressed,
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(label),
        );
    Widget primary(String label, VoidCallback onPressed) =>
        FilledButton(onPressed: _busy ? null : onPressed, child: Text(label));
    Widget secondary(String label, VoidCallback onPressed) =>
        OutlinedButton(onPressed: _busy ? null : onPressed, child: Text(label));

    final buttons = switch (p.status) {
      ProposalStatus.draft => [danger('Delete', _delete), primary('Mark as sent', () => _status(ProposalStatus.sent, 'Marked as sent.'))],
      ProposalStatus.sent => [
          danger('Declined', () => _status(ProposalStatus.declined, 'Marked as declined.')),
          primary('Client accepted', () => _status(ProposalStatus.accepted, 'Accepted. Turn it into a project when you start.')),
        ],
      ProposalStatus.declined => [danger('Delete', _delete), secondary('Reopen as draft', () => _status(ProposalStatus.draft, 'Back to draft.'))],
      ProposalStatus.accepted when p.projectId == null => [primary('Create project', _createProject)],
      ProposalStatus.accepted => [
          secondary('View project', () => pushScreen(context, ProjectDetailScreen(projectId: p.projectId!))),
        ],
    };
    return BottomActionBar(children: buttons);
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style?.copyWith(color: bold ? AppColors.ink : AppColors.muted, fontWeight: bold ? FontWeight.w800 : null))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, textAlign: TextAlign.end, style: style?.copyWith(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text, {this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 9, right: 10),
              child: Icon(Icons.circle, size: 6, color: AppColors.primary),
            ),
            Expanded(child: Text(text, style: style)),
          ],
        ),
      );
}

/// A plain-text version for sharing: the parts a client reads, in the web page's order.
String proposalAsText(Proposal p, {required String from}) {
  final c = p.content;
  final out = StringBuffer()
    ..writeln(c.title)
    ..writeln('Prepared for ${p.clientName}${from.isEmpty ? '' : ' by $from'}');
  void section(String title, String body) {
    if (body.trim().isEmpty) return;
    out
      ..writeln()
      ..writeln(title.toUpperCase())
      ..writeln(body.trim());
  }

  section('Summary', c.summary);
  section('Scope of work', c.scope);
  section('Deliverables', c.deliverables.map((d) => '• $d').join('\n'));
  section('Timeline', c.timeline.map((t) => '• ${t.phase}${t.duration.isEmpty ? '' : ' (${t.duration})'}${t.description.isEmpty ? '' : ': ${t.description}'}').join('\n'));
  if (c.pricing.isNotEmpty) {
    section('Investment', [
      for (final line in c.pricing) '• ${line.item}: ${money(line.amount, p.currency)}',
      'Total: ${money(c.pricingTotal, p.currency)}',
    ].join('\n'));
  }
  section('To confirm before we start', c.questions.map((q) => '• $q').join('\n'));
  section('Terms', c.terms);
  return out.toString().trimRight();
}
