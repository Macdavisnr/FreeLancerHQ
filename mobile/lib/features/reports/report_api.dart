import '../../core/api_client.dart';
import '../../core/format.dart';

class ReportMonth {
  ReportMonth({required this.month, required this.revenue, required this.expenses, required this.profit});
  final DateTime month; // first day of the month
  final double revenue;
  final double expenses;
  final double profit;
}

/// Mirrors src/types/report.ts. All amounts in the home currency.
class Report {
  Report({
    required this.revenueThisMonth,
    required this.revenueLastMonth,
    required this.expensesThisMonth,
    required this.profitThisMonth,
    required this.outstanding,
    required this.outstandingCount,
    required this.months,
  });

  final double revenueThisMonth;
  final double revenueLastMonth;
  final double expensesThisMonth;
  final double profitThisMonth;
  final double outstanding;
  final int outstandingCount;
  final List<ReportMonth> months; // last 6 months, oldest first

  /// % change vs last month, or null when last month was 0.
  double? get revenueChange =>
      revenueLastMonth == 0 ? null : (revenueThisMonth - revenueLastMonth) / revenueLastMonth * 100;

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        revenueThisMonth: toDouble(j['revenueThisMonth']),
        revenueLastMonth: toDouble(j['revenueLastMonth']),
        expensesThisMonth: toDouble(j['expensesThisMonth']),
        profitThisMonth: toDouble(j['profitThisMonth']),
        outstanding: toDouble(j['outstanding']),
        outstandingCount: (j['outstandingCount'] as num?)?.toInt() ?? 0,
        months: [
          for (final m in j['months'] as List? ?? const [])
            ReportMonth(
              month: parseDate(m['month'] as String?) ?? today(),
              revenue: toDouble(m['revenue']),
              expenses: toDouble(m['expenses']),
              profit: toDouble(m['profit']),
            ),
        ],
      );
}

class ReportApi {
  ReportApi(this._api);
  final ApiClient _api;

  Future<Report> get() async => Report.fromJson(await _api.get('/reports') as Map<String, dynamic>);
}
