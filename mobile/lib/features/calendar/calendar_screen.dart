import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../invoices/invoice_detail_screen.dart';
import '../projects/project_detail_screen.dart';
import 'calendar_api.dart';
import 'event_form_screen.dart';

/// Label, icon and colours per kind. The same colours as the web's calendar and the dashboard's
/// "Upcoming" list, so an item looks the same everywhere.
class CalendarKindStyle {
  const CalendarKindStyle(this.label, this.icon, this.dot, this.color, this.background);
  final String label;
  final IconData icon;
  final Color dot;
  final Color color;
  final Color background;

  static const _slate = CalendarKindStyle(
      'Project starts', LucideIcons.flag, Color(0xFF94A3B8), Color(0xFF334155), Color(0xFFF1F5F9)); // slate-400/700/100

  static CalendarKindStyle of(String kind) => switch (kind) {
        'task' => CalendarKindStyle('Task due', LucideIcons.listTodo, const Color(0xFF10B981), Tone.green.strong, Tone.green.faint),
        'project_start' => _slate,
        'project_deadline' =>
          CalendarKindStyle('Project deadline', LucideIcons.folderKanban, const Color(0xFF0EA5E9), Tone.blue.strong, Tone.blue.faint),
        'invoice_due' =>
          CalendarKindStyle('Invoice due', LucideIcons.fileText, AppColors.accent, const Color(0xFF92400E), Tone.amber.faint),
        _ => CalendarKindStyle('Event', LucideIcons.calendarDays, AppColors.primary, Tone.brand.strong, Tone.brand.faint),
      };

  static const kinds = ['event', 'task', 'project_start', 'project_deadline', 'invoice_due'];
}

/// The 42 days (6 weeks, Monday first) shown for a month, including the spill-over days.
List<DateTime> monthGrid(int year, int month) {
  final first = DateTime(year, month, 1);
  final offset = first.weekday - 1; // weekday: Monday = 1 ... Sunday = 7
  return List.generate(42, (i) => DateTime(year, month, 1 - offset + i));
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Meetings, task due dates, project dates and invoice due dates on one month grid.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month = DateTime(today().year, today().month); // the first of the month on screen
  late DateTime _selected = today();
  CalendarRange? _data;
  Object? _error;
  int _request = 0; // only the newest request may fill the screen
  DataChanges? _changes;

  List<DateTime> get _days => monthGrid(_month.year, _month.month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload after an event is saved or deleted (or anything else changes).
    final changes = context.read<DataChanges>();
    if (changes != _changes) {
      _changes?.removeListener(_load);
      _changes = changes..addListener(_load);
    }
  }

  @override
  void dispose() {
    _changes?.removeListener(_load);
    super.dispose();
  }

  /// Asks only for the 6 weeks on screen. Swiping through months quickly can't show an older
  /// month's answer: each request has a number and only the newest one is used.
  Future<void> _load() async {
    final request = ++_request;
    final days = _days;
    if (_error != null) setState(() => _error = null);
    try {
      final data = await context.read<CalendarApi>().range(days.first, days.last);
      if (mounted && request == _request) setState(() => _data = data);
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = e);
    }
  }

  void _showMonth(DateTime month, {DateTime? select}) {
    setState(() {
      _month = DateTime(month.year, month.month);
      // The first of the month, or today when coming back to this month.
      _selected = select ?? (_month.year == today().year && _month.month == today().month ? today() : _month);
      _data = null; // no dots from the old month while the new one loads
    });
    _load();
  }

  void _moveMonth(int delta) => _showMonth(DateTime(_month.year, _month.month + delta));

  void _selectDay(DateTime day) {
    if (day.month != _month.month) {
      _showMonth(day, select: day); // a spill-over day moves the calendar there
    } else {
      setState(() => _selected = day);
    }
  }

  Future<void> _openEvent({CalendarEvent? event}) async {
    final saved = await pushScreen<CalendarEvent>(context, EventFormScreen(event: event, date: _selected));
    if (saved == null || !mounted) return;
    // Follow the event to its day, even in another month.
    if (saved.date.year == _month.year && saved.date.month == _month.month) {
      setState(() => _selected = saved.date);
    } else {
      _showMonth(saved.date, select: saved.date);
    }
  }

  void _openItem(CalendarItem item) {
    final link = item.link;
    if (item.kind == 'event' || link == null) {
      final event = _data?.events.where((e) => e.id == item.id).firstOrNull;
      if (event != null) _openEvent(event: event);
      return;
    }
    final id = link.split('/').last;
    if (link.startsWith('/invoices/')) {
      pushScreen(context, InvoiceDetailScreen(invoiceId: id));
    } else if (link.startsWith('/projects/')) {
      pushScreen(context, ProjectDetailScreen(projectId: id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final byDay = <DateTime, List<CalendarItem>>{};
    for (final item in _data?.items ?? const <CalendarItem>[]) {
      (byDay[item.date] ??= []).add(item);
    }
    final selectedItems = byDay[_selected] ?? const <CalendarItem>[];
    final dayTitle = DateFormat('EEEE d MMMM').format(_selected);

    return Scaffold(
      appBar: detailAppBar(context, 'Calendar'),
      floatingActionButton: FloatingActionButton.large(
        heroTag: null,
        tooltip: 'New event',
        onPressed: () => _openEvent(),
        child: const Icon(LucideIcons.plus, size: 32),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
          children: [
            AppCard(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MonthHeader(
                    month: _month,
                    loading: _data == null && _error == null,
                    onPrevious: () => _moveMonth(-1),
                    onNext: () => _moveMonth(1),
                    onToday: () => _showMonth(today(), select: today()),
                  ),
                  const SizedBox(height: 10),
                  // Swipe left / right for the next / previous month.
                  GestureDetector(
                    onHorizontalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v.abs() > 250) _moveMonth(v < 0 ? 1 : -1);
                    },
                    child: _MonthGrid(
                      days: _days,
                      month: _month,
                      selected: _selected,
                      byDay: byDay,
                      onSelect: _selectDay,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const _Legend(),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ErrorBanner(_error.toString()),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: _load, child: const Text('Try again')),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(_sameDay(_selected, today()) ? 'Today, $dayTitle' : dayTitle,
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openEvent(),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            if (_data == null && _error == null)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (_data != null && selectedItems.isEmpty)
              const EmptyState('Nothing on this day.', icon: LucideIcons.calendarCheck)
            else if (selectedItems.isNotEmpty)
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Column(
                  children: [
                    for (final (i, item) in selectedItems.indexed) ...[
                      if (i > 0) const Divider(height: 1, indent: 64),
                      _ItemRow(item, onTap: () => _openItem(item)),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.loading,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });
  final DateTime month;
  final bool loading;
  final VoidCallback onPrevious, onNext, onToday;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(DateFormat('MMMM yyyy').format(month),
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
              ),
              if (loading) ...[
                const SizedBox(width: 10),
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ],
          ),
        ),
        IconButton(tooltip: 'Previous month', onPressed: onPrevious, icon: const Icon(LucideIcons.chevronLeft)),
        TextButton(onPressed: onToday, child: const Text('Today')),
        IconButton(tooltip: 'Next month', onPressed: onNext, icon: const Icon(LucideIcons.chevronRight)),
      ],
    );
  }
}

/// Weekday names over 6 rows of 7 days. Each day shows up to 4 coloured dots.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.days,
    required this.month,
    required this.selected,
    required this.byDay,
    required this.onSelect,
  });
  final List<DateTime> days;
  final DateTime month;
  final DateTime selected;
  final Map<DateTime, List<CalendarItem>> byDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // 1 Jan 2024 was a Monday: format 7 days from it to get the weekday names.
    final weekdays = [for (var i = 0; i < 7; i++) DateFormat('E').format(DateTime(2024, 1, 1 + i))];
    final now = today();

    Widget day(DateTime d) {
      final items = byDay[d] ?? const <CalendarItem>[];
      final inMonth = d.month == month.month;
      final isSelected = _sameDay(d, selected);
      final isToday = _sameDay(d, now);
      final count = items.isEmpty ? '' : ', ${items.length} item${items.length == 1 ? '' : 's'}';
      return Semantics(
        button: true,
        selected: isSelected,
        label: '${DateFormat('d MMMM').format(d)}$count',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onSelect(d),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primaryTint : null,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: isToday ? const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle) : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${d.day}',
                      style: text.bodyMedium?.copyWith(
                        fontWeight: isToday || inMonth ? FontWeight.w700 : FontWeight.w400,
                        color: isToday ? Colors.white : inMonth ? AppColors.ink : AppColors.hint.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final item in items.take(4))
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(color: CalendarKindStyle.of(item.kind).dot, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (final w in weekdays)
              Expanded(
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(w, style: text.labelMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week < 6; week++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final d in days.skip(week * 7).take(7)) Expanded(child: day(d))],
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted);
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        for (final kind in CalendarKindStyle.kinds)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: CalendarKindStyle.of(kind).dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(CalendarKindStyle.of(kind).label, style: style),
            ],
          ),
      ],
    );
  }
}

/// Icon, title (struck through when done), "Task due · Brand site · Done", and the time.
class _ItemRow extends StatelessWidget {
  const _ItemRow(this.item, {required this.onTap});
  final CalendarItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = CalendarKindStyle.of(item.kind);
    final details = [
      style.label,
      if (item.subtitle.isNotEmpty) item.subtitle,
      if (item.done) item.kind == 'invoice_due' ? 'Paid' : 'Done',
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(style.icon, color: style.color, background: style.background, size: 38),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: item.done ? AppColors.muted : AppColors.ink,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(details, style: text.bodyMedium?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(item.time ?? 'All day', style: text.bodyMedium?.copyWith(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}
