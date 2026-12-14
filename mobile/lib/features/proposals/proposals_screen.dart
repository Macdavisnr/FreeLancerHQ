import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'proposal_api.dart';
import 'proposal_detail_screen.dart';
import 'proposal_form_screen.dart';

/// "Win the work before it starts": every proposal, newest first, opened from More.
class ProposalsScreen extends StatefulWidget {
  const ProposalsScreen({super.key});

  @override
  State<ProposalsScreen> createState() => _ProposalsScreenState();
}

class _ProposalsScreenState extends State<ProposalsScreen> {
  ProposalStatus? _filter; // null = all

  @override
  Widget build(BuildContext context) {
    final api = context.read<ProposalApi>();
    return Scaffold(
      appBar: detailAppBar(context, 'Proposals'),
      floatingActionButton: FloatingActionButton.large(
        heroTag: null,
        tooltip: 'New proposal',
        onPressed: () => pushScreen(context, const ProposalFormScreen()),
        child: const Icon(LucideIcons.plus, size: 32),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterPills<ProposalStatus?>(
            options: [(null, 'All'), for (final s in ProposalStatus.values) (s, s.label)],
            selected: _filter,
            onSelected: (f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: AsyncBody<List<Proposal>>(
              load: api.list,
              builder: (context, proposals, reload) {
                final shown = proposals.where((p) => _filter == null || p.status == _filter).toList();
                return RefreshIndicator(
                  onRefresh: reload,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                    itemCount: shown.isEmpty ? 1 : shown.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => shown.isEmpty
                        ? EmptyState(
                            _filter == null
                                ? 'No proposals yet. Tap + to write one, or let the AI draft it from the job post.'
                                : 'Nothing here.',
                            icon: LucideIcons.fileSignature,
                          )
                        : _ProposalCard(shown[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard(this.proposal);
  final Proposal proposal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = proposal;
    final when = switch (p.status) {
      ProposalStatus.sent when p.sentAt != null => 'Sent ${longDate(p.sentAt!)}',
      ProposalStatus.accepted || ProposalStatus.declined when p.respondedAt != null =>
        '${p.status.label} ${longDate(p.respondedAt!)}',
      _ => 'Created ${longDate(p.createdAt)}',
    };
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => pushScreen(context, ProposalDetailScreen(proposalId: p.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    Text(p.clientName, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(p.status.label, color: p.status.color, background: p.status.background),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(when, style: text.bodyMedium?.copyWith(color: AppColors.muted))),
              if (p.budget > 0) Text(money(p.budget, p.currency), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}
