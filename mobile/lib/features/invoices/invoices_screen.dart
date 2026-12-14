import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'invoice_api.dart';
import 'invoice_detail_screen.dart';
import 'new_invoice_screen.dart';

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  InvoiceStatus? _filter; // null = All

  @override
  Widget build(BuildContext context) {
    final api = context.read<InvoiceApi>();

    return Scaffold(
      floatingActionButton: FloatingActionButton.large(
        heroTag: null,
        tooltip: 'New invoice',
        onPressed: () => pushScreen(context, const NewInvoiceScreen()),
        child: const Icon(LucideIcons.plus, size: 32),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageTitle('Invoices'),
            FilterPills<InvoiceStatus?>(
              options: [(null, 'All'), for (final s in InvoiceStatus.values) (s, s.label)],
              selected: _filter,
              onSelected: (s) => setState(() => _filter = s),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: AsyncBody<List<Invoice>>(
                load: api.list,
                builder: (context, invoices, reload) {
                  final shown = _filter == null ? invoices : invoices.where((i) => i.status == _filter).toList();
                  return RefreshIndicator(
                    onRefresh: reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      itemCount: shown.isEmpty ? 1 : shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => shown.isEmpty
                          ? EmptyState(
                              _filter == null ? 'No invoices yet. Tap + to create one.' : 'No ${_filter!.label.toLowerCase()} invoices.',
                              icon: LucideIcons.fileText,
                            )
                          : InvoiceCard(shown[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One invoice in a list (also used on the client screen).
class InvoiceCard extends StatelessWidget {
  const InvoiceCard(this.invoice, {super.key, this.compact = false});
  final Invoice invoice;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final i = invoice;
    final dateLine = i.status == InvoiceStatus.paid ? 'Issued ${shortDate(i.issueDate)}' : 'Due ${shortDate(i.dueDate)}';

    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => pushScreen(context, InvoiceDetailScreen(invoiceId: i.id)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.reference, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (!compact) Text(i.clientName, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                SizedBox(height: compact ? 0 : 10),
                Text(dateLine, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(i.total, i.currency), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              StatusBadge(i.status.label, color: i.status.color, background: i.status.background),
            ],
          ),
        ],
      ),
    );
  }
}
