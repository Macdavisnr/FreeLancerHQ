import 'package:intl/intl.dart';

/// "₦1,850,000" (no decimals for whole amounts, two otherwise).
String money(num amount, String currency) {
  final whole = amount == amount.roundToDouble();
  return NumberFormat.simpleCurrency(name: currency, decimalDigits: whole ? 0 : 2).format(amount);
}

/// "₦1.85M", "₦620K": short amounts for chart labels.
String compactMoney(num amount, String currency) =>
    NumberFormat.compactSimpleCurrency(name: currency).format(amount);

/// Reads a JSON number that may arrive as int, double or (defensively) a string.
double toDouble(Object? v) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s) ?? 0,
      _ => 0,
    };

/// The API sends dates as 'YYYY-MM-DD'. Parsed as a local calendar date (midnight).
DateTime? parseDate(String? s) {
  if (s == null || s.isEmpty) return null;
  final p = s.split('-');
  if (p.length < 3) return DateTime.tryParse(s)?.toLocal();
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2].substring(0, 2)));
}

/// DateTime -> 'YYYY-MM-DD' for the API.
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// "20 Oct"
String shortDate(DateTime d) => DateFormat('d MMM').format(d);

/// "20 Oct 2026"
String longDate(DateTime d) => DateFormat('d MMM yyyy').format(d);

int daysFromToday(DateTime d) => DateTime(d.year, d.month, d.day).difference(today()).inDays;

/// "Today", "Tomorrow", "Friday" (within a week), otherwise "20 Oct".
String friendlyDay(DateTime d) {
  final days = daysFromToday(d);
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  if (days == -1) return 'Yesterday';
  if (days > 1 && days < 7) return DateFormat('EEEE').format(d);
  return shortDate(d);
}

/// "in 11 days", "today", "3 days ago"
String relativeDays(DateTime d) {
  final days = daysFromToday(d);
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days == -1) return 'yesterday';
  return days > 0 ? 'in $days days' : '${-days} days ago';
}

/// "2h ago", "5m ago", "6 Oct"
String timeAgo(DateTime t) {
  final diff = DateTime.now().difference(t);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return shortDate(t);
}

/// "Brand site" -> "BS", "Acme Ltd" -> "AL", "Kemi" -> "KE"
String initials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first.substring(0, words.first.length.clamp(1, 2)).toUpperCase();
  return (words[0][0] + words[1][0]).toUpperCase();
}
