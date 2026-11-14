import '../../core/api_client.dart';
import '../../core/format.dart';

class UpcomingItem {
  UpcomingItem({required this.kind, required this.label, required this.date, required this.time});
  final String kind; // event | task | project | invoice
  final String label;
  final DateTime date;
  final String? time; // 'HH:MM' or null
}

class MonthRevenue {
  MonthRevenue({required this.month, required this.amount});
  final DateTime month; // first day of the month
  final double amount;
}

/// Mirrors src/types/dashboard.ts. All amounts in the home currency.
class Dashboard {
  Dashboard({
    required this.revenueThisMonth,
    required this.revenueLastMonth,
    required this.outstanding,
    required this.outstandingCount,
    required this.activeProjects,
    required this.projectsDueThisWeek,
    required this.expensesThisMonth,
    required this.revenueByMonth,
    required this.upcoming,
  });

  final double revenueThisMonth;
  final double revenueLastMonth;
  final double outstanding;
  final int outstandingCount;
  final int activeProjects;
  final int projectsDueThisWeek;
  final double expensesThisMonth;
  final List<MonthRevenue> revenueByMonth; // last 6 months, oldest first
  final List<UpcomingItem> upcoming;

  /// % change vs last month, or null when last month was 0.
  double? get revenueChange =>
      revenueLastMonth == 0 ? null : (revenueThisMonth - revenueLastMonth) / revenueLastMonth * 100;

  factory Dashboard.fromJson(Map<String, dynamic> j) => Dashboard(
        revenueThisMonth: toDouble(j['revenueThisMonth']),
        revenueLastMonth: toDouble(j['revenueLastMonth']),
        outstanding: toDouble(j['outstanding']),
        outstandingCount: (j['outstandingCount'] as num?)?.toInt() ?? 0,
        activeProjects: (j['activeProjects'] as num?)?.toInt() ?? 0,
        projectsDueThisWeek: (j['projectsDueThisWeek'] as num?)?.toInt() ?? 0,
        expensesThisMonth: toDouble(j['expensesThisMonth']),
        revenueByMonth: [
          for (final m in j['revenueByMonth'] as List? ?? const [])
            MonthRevenue(month: parseDate(m['month'] as String?) ?? today(), amount: toDouble(m['amount'])),
        ],
        upcoming: [
          for (final u in j['upcoming'] as List? ?? const [])
            UpcomingItem(
              kind: u['kind'] as String? ?? '',
              label: u['label'] as String? ?? '',
              date: parseDate(u['date'] as String?) ?? today(),
              time: u['time'] as String?,
            ),
        ],
      );
}

class DashboardApi {
  DashboardApi(this._api);
  final ApiClient _api;

  Future<Dashboard> get() async => Dashboard.fromJson(await _api.get('/dashboard') as Map<String, dynamic>);
}
