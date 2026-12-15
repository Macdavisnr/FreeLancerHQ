import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'report_api.dart';

/// "How your business is performing": this month's numbers and the last 6 months, opened from
/// More or the dashboard.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<ReportApi>();
    return AsyncBody<Report>(
      load: api.get,
      frame: detailFrame(context, 'Reports'),
      builder: (context, report, reload) => Scaffold(
        appBar: detailAppBar(context, 'Reports', actions: [
          Builder(
            builder: (button) => IconButton(
              tooltip: 'Export',
              icon: const Icon(LucideIcons.download),
              onPressed: () => _export(button, report),
            ),
          ),
        ]),
        body: RefreshIndicator(onRefresh: reload, child: _ReportView(report)),
      ),
    );
  }

  /// The mobile version of the web's "Export": the same CSV, as a file to save or send.
  Future<void> _export(BuildContext context, Report report) async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(utf8.encode(reportCsv(report)), mimeType: 'text/csv')],
      fileNameOverrides: ['freelancehq-report.csv'],
      subject: 'FreelanceHQ report',
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }
}

/// "+42.9%" / "−12.0%"
String _percent(double v) => '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1)}%';

/// The monthly figures, as the web's export writes them: every cell quoted, months in full.
String reportCsv(Report report) {
  String cell(Object v) => '"${v.toString().replaceAll('"', '""')}"';
  String amount(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  return [
    ['Month', 'Revenue', 'Expenses', 'Profit'],
    for (final m in report.months)
      [DateFormat('MMMM yyyy').format(m.month), amount(m.revenue), amount(m.expenses), amount(m.profit)],
  ].map((row) => row.map(cell).join(',')).join('\n');
}

class _ReportView extends StatelessWidget {
  const _ReportView(this.report);
  final Report report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final currency = context.watch<AppSettings>().currency;
    final growth = r.revenueChange;
    String asMoney(double v) => money(v, currency);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text('How your business is performing.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 16),
        TwoUp(
          StatCard(
            icon: LucideIcons.trendingUp,
            tone: Tone.green,
            label: 'Revenue',
            value: asMoney(r.revenueThisMonth),
            note: growth == null ? 'Received this month' : '${_percent(growth)} vs last month',
          ),
          StatCard(
            icon: LucideIcons.receipt,
            tone: Tone.red,
            label: 'Expenses',
            value: asMoney(r.expensesThisMonth),
            note: 'This month',
          ),
        ),
        const SizedBox(height: 12),
        TwoUp(
          StatCard(
            icon: LucideIcons.piggyBank,
            tone: Tone.blue,
            label: 'Estimated profit',
            value: asMoney(r.profitThisMonth),
            note: 'Revenue minus expenses',
          ),
          StatCard(
            icon: LucideIcons.hourglass,
            tone: Tone.amber,
            label: 'Outstanding',
            value: asMoney(r.outstanding),
            note: '${r.outstandingCount} invoice${r.outstandingCount == 1 ? '' : 's'}',
          ),
        ),
        const SizedBox(height: 16),
        _Chart(months: r.months, currency: currency),
        const SectionTitle('Month by month'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (i, m) in r.months.reversed.indexed) ...[
                if (i > 0) const Divider(height: 1),
                _MonthRow(m, currency: currency),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Revenue and expenses side by side for each month, like the web's chart.
class _Chart extends StatelessWidget {
  const _Chart({required this.months, required this.currency});
  final List<ReportMonth> months;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final maxAmount = months.fold<double>(1, (m, r) => math.max(m, math.max(r.revenue, r.expenses)));
    Widget bar(double amount, Color color) => Expanded(
          child: FractionallySizedBox(
            heightFactor: math.max(amount / maxAmount, 0.02),
            alignment: Alignment.bottomCenter,
            child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
          ),
        );
    Widget legend(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Text(label, style: text.bodyMedium?.copyWith(color: AppColors.muted)),
          ],
        );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Revenue and expenses, last 6 months', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 18),
          SizedBox(
            height: 160,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, m) in months.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      label: '${DateFormat('MMMM yyyy').format(m.month)}: revenue ${money(m.revenue, currency)}, '
                          'expenses ${money(m.expenses, currency)}',
                      child: ExcludeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [bar(m.revenue, AppColors.primary), const SizedBox(width: 3), bar(m.expenses, AppColors.coral)],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, m) in months.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Text(DateFormat('MMM').format(m.month),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: text.labelMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w500)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 18, runSpacing: 6, children: [legend(AppColors.primary, 'Revenue'), legend(AppColors.coral, 'Expenses')]),
        ],
      ),
    );
  }
}

/// "December 2026" with revenue, expenses and profit (red when it's a loss).
class _MonthRow extends StatelessWidget {
  const _MonthRow(this.month, {required this.currency});
  final ReportMonth month;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final m = month;
    final muted = text.bodyMedium?.copyWith(color: AppColors.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat('MMMM yyyy').format(m.month), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('Revenue ${money(m.revenue, currency)}', style: muted),
                Text('Expenses ${money(m.expenses, currency)}', style: muted),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Profit', style: muted),
                Text(
                  money(m.profit, currency),
                  textAlign: TextAlign.end,
                  style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800, color: m.profit < 0 ? AppColors.red : AppColors.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
