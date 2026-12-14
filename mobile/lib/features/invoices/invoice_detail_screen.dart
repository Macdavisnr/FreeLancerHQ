import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/app_state.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'invoice_api.dart';
import 'record_payment_sheet.dart';

class InvoiceDetailScreen extends StatelessWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final String invoiceId;

  @override
  Widget build(BuildContext context) {
    final api = context.read<InvoiceApi>();
    return AsyncBody<InvoiceDetail>(
      load: () => api.get(invoiceId),
      frame: detailFrame(context, 'Invoice'),
      builder: (context, detail, reload) => _InvoiceDetailView(detail: detail, reload: reload),
    );
  }
}

class _InvoiceDetailView extends StatefulWidget {
  const _InvoiceDetailView({required this.detail, required this.reload});
  final InvoiceDetail detail;
  final Future<void> Function() reload;

  @override
  State<_InvoiceDetailView> createState() => _InvoiceDetailViewState();
}

class _InvoiceDetailViewState extends State<_InvoiceDetailView> {
  bool _busy = false;

  Invoice get _invoice => widget.detail.invoice;

  /// Marks the invoice as sent (optionally emailing the client), then refreshes everything.
  Future<void> _send({required bool email}) async {
    setState(() => _busy = true);
    try {
      await context.read<InvoiceApi>().send(_invoice.id, email: email);
      if (!mounted) return;
      context.read<DataChanges>().changed();
      showMessage(context, email ? 'Invoice emailed to ${_invoice.clientEmail}.' : 'Invoice marked as sent.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    final token = _invoice.publicToken;
    if (token == null) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: 'Invoice ${_invoice.reference}: $webBaseUrl/i/$token',
      subject: 'Invoice ${_invoice.reference}',
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _recordPayment() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => RecordPaymentSheet(invoice: _invoice),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final i = _invoice;
    final cur = i.currency;
    final isPaid = i.status == InvoiceStatus.paid;
    final dueDays = daysFromToday(i.dueDate);
    final dueLine = isPaid
        ? 'Paid in full'
        : dueDays < 0
            ? 'Was due ${longDate(i.dueDate)}, ${-dueDays} days ago'
            : 'Due ${longDate(i.dueDate)}, ${relativeDays(i.dueDate)}';

    return Scaffold(
      appBar: detailAppBar(context, i.reference, actions: [
        Center(child: StatusBadge(i.status.label, color: i.status.color, background: i.status.background)),
      ]),
      body: RefreshIndicator(
        onRefresh: widget.reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            HeroCard(
              label: isPaid ? 'Total' : 'Balance due',
              value: money(isPaid ? i.total : i.balance, cur),
              footer: Text(dueLine, style: text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.9))),
              background: isPaid ? AppColors.green : AppColors.primary,
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                children: [
                  for (final item in widget.detail.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.description, style: text.titleMedium),
                                Text('${_qty(item.quantity)} × ${money(item.unitPrice, cur)}',
                                    style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(money(item.amount, cur), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
                  if (i.tax > 0) ...[
                    _TotalRow('Subtotal', money(i.subtotal, cur)),
                    _TotalRow('Tax (${_qty(i.taxRate)}%)', money(i.tax, cur)),
                  ],
                  _TotalRow('Total', money(i.total, cur), bold: true),
                  if (i.paid > 0 && !isPaid) ...[
                    _TotalRow('Paid', '− ${money(i.paid, cur)}'),
                    _TotalRow('Balance due', money(i.balance, cur), bold: true),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.clientName, style: text.titleMedium),
                    if (i.clientEmail.isNotEmpty)
                      Text(i.clientEmail, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                    if (i.projectName != null) ...[
                      const SizedBox(height: 6),
                      Text('Project: ${i.projectName}', style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                    ],
                  ],
                ),
              ),
            ),
            if (widget.detail.payments.isNotEmpty) ...[
              const SectionTitle('Payments'),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  children: [
                    for (final p in widget.detail.payments)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(longDate(p.paidOn), style: text.titleMedium),
                                  if (p.method.isNotEmpty || p.note.isNotEmpty)
                                    Text([p.method, p.note].where((s) => s.isNotEmpty).join(' · '),
                                        style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                                ],
                              ),
                            ),
                            Text(money(p.amount, cur),
                                style: text.titleMedium?.copyWith(color: AppColors.green, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (i.notes.isNotEmpty) ...[
              const SectionTitle('Notes'),
              AppCard(
                padding: const EdgeInsets.all(20),
                child: SizedBox(width: double.infinity, child: Text(i.notes, style: text.bodyLarge)),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _actions(),
    );
  }

  Widget _actions() {
    final i = _invoice;
    if (i.status == InvoiceStatus.draft) {
      return BottomActionBar(children: [
        OutlinedButton(onPressed: _busy ? null : () => _send(email: false), child: const Text('Mark as sent')),
        FilledButton(
          onPressed: _busy || i.clientEmail.isEmpty ? null : () => _send(email: true),
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : const Text('Email invoice'),
        ),
      ]);
    }
    return BottomActionBar(children: [
      OutlinedButton(onPressed: i.publicToken == null ? null : _share, child: const Text('Share link')),
      if (i.status != InvoiceStatus.paid)
        FilledButton(onPressed: _recordPayment, child: const Text('Record payment')),
    ]);
  }
}

String _qty(double q) => q == q.roundToDouble() ? q.toInt().toString() : q.toString();

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          color: bold ? AppColors.ink : AppColors.muted,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [Expanded(child: Text(label, style: style)), Text(value, style: style)]),
    );
  }
}
