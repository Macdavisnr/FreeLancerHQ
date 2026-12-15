import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/account_sheet.dart';
import '../auth/auth_controller.dart';
import '../calendar/calendar_screen.dart';
import '../invoices/new_invoice_screen.dart';
import '../notifications/notification_api.dart';
import '../notifications/notifications_screen.dart';
import '../reports/reports_screen.dart';
import 'dashboard_api.dart';

/// "Home" tab: welcome banner, stat cards, revenue chart and what's coming up.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dashboardApi = context.read<DashboardApi>();
    final notificationApi = context.read<NotificationApi>();

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          SafeArea(
            bottom: false,
            child: AsyncBody<(Dashboard, int)>(
              load: () async {
                final results = await Future.wait([dashboardApi.get(), notificationApi.list()]);
                return (results[0] as Dashboard, (results[1] as (List<AppNotification>, int)).$2);
              },
              builder: (context, data, reload) => RefreshIndicator(
                onRefresh: reload,
                child: _DashboardBody(dashboard: data.$1, unread: data.$2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "+42.9%" / "−12.5%" (a real minus sign, as on the web).
String _percent(double value) => '${value >= 0 ? '+' : '−'}${value.abs().toStringAsFixed(1)}%';

class _DashboardBody extends StatefulWidget {
  const _DashboardBody({required this.dashboard, required this.unread});
  final Dashboard dashboard;
  final int unread;

  @override
  State<_DashboardBody> createState() => _DashboardBodyState();
}

class _DashboardBodyState extends State<_DashboardBody> with SingleTickerProviderStateMixin {
  // One timeline for the whole entrance; each element animates during its own slice of it.
  // It plays once when the data first arrives, not again on pull-to-refresh.
  static const _totalMs = 1700;
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: _totalMs));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1; // Reduce Motion: everything in its final place, numbers at their real value
    } else if (_intro.isDismissed) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// 0 → 1 between [startMs] and [startMs] + [lengthMs] of the timeline.
  Animation<double> _slice(int startMs, {int lengthMs = 600, Curve curve = easeOutSoft}) => _intro.drive(
      CurveTween(curve: Interval(startMs / _totalMs, math.min(1, (startMs + lengthMs) / _totalMs), curve: curve)));

  /// A stat card whose number counts up from 0 to [target] while the card rises in.
  Widget _countingStat(int n, {required double target, required String Function(double) format,
      required IconData icon, required Tone tone, required String label, required String note}) {
    final count = _slice(n * 70, lengthMs: 900, curve: Curves.easeOutCubic);
    return _Reveal(
      _slice(n * 70),
      child: AnimatedBuilder(
        animation: count,
        // Whole numbers while moving (no flickering decimals), the exact amount at the end.
        builder: (context, _) => StatCard(
          icon: icon,
          tone: tone,
          label: label,
          value: format(count.value < 1 ? (target * count.value).roundToDouble() : target),
          note: note,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dashboard;
    final currency = context.watch<AppSettings>().currency;
    final name = (context.watch<AuthController>().user?.name ?? '').split(' ').first;
    final growth = d.revenueChange;
    String asMoney(double v) => money(v, currency);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        _Reveal(_slice(0), child: _WelcomeBanner(name: name, unread: widget.unread)),
        const SizedBox(height: 16),
        TwoUp(
          _countingStat(1,
              target: d.revenueThisMonth,
              format: asMoney,
              icon: LucideIcons.trendingUp,
              tone: Tone.green,
              label: 'Revenue',
              note: growth == null ? 'Received this month' : '${_percent(growth)} vs last month'),
          _countingStat(2,
              target: d.outstanding,
              format: asMoney,
              icon: LucideIcons.hourglass,
              tone: Tone.amber,
              label: 'Outstanding',
              note: '${d.outstandingCount} unpaid invoice${d.outstandingCount == 1 ? '' : 's'}'),
        ),
        const SizedBox(height: 12),
        TwoUp(
          _countingStat(3,
              target: d.activeProjects.toDouble(),
              format: (v) => v.toInt().toString(),
              icon: LucideIcons.folderKanban,
              tone: Tone.blue,
              label: 'Active projects',
              note: '${d.projectsDueThisWeek} due this week'),
          _countingStat(4,
              target: d.expensesThisMonth,
              format: asMoney,
              icon: LucideIcons.receipt,
              tone: Tone.red,
              label: 'Expenses',
              note: 'This month'),
        ),
        const SizedBox(height: 16),
        _Reveal(
          _slice(5 * 70),
          child: _RevenueChart(
            months: d.revenueByMonth,
            growth: growth,
            currency: currency,
            bar: (i) => _slice(5 * 70 + i * 90, lengthMs: 900),
          ),
        ),
        const SizedBox(height: 16),
        _Reveal(
          _slice(6 * 70),
          child: _UpcomingCard(items: d.upcoming.take(6).toList(), row: (i) => _slice(6 * 70 + i * 60)),
        ),
      ],
    );
  }
}

/// Fades [child] in while it slides up 14px, as [animation] goes from 0 to 1.
class _Reveal extends StatelessWidget {
  const _Reveal(this.animation, {required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) => Transform.translate(offset: Offset(0, 14 * (1 - animation.value)), child: child),
        child: child,
      ),
    );
  }
}

// ───────────────────────── Background ─────────────────────────

/// A blurred-looking colour blob that wanders slowly in an endless loop (the web's `drift` keyframes).
/// It holds still with Reduce Motion on, and pauses with its tab (TickerMode in AppShell).
class _DriftingBlob extends StatefulWidget {
  const _DriftingBlob({required this.size, required this.color, this.seconds = 22, this.startAt = 0});
  final double size;
  final Color color;
  final int seconds; // one full loop
  final double startAt; // 0..1 into the loop, so blobs never move in sync

  @override
  State<_DriftingBlob> createState() => _DriftingBlobState();
}

class _DriftingBlobState extends State<_DriftingBlob> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds), value: widget.startAt);

  // (x, y) as a fraction of the blob's size, and scale: 0% → 33% → 66% → 100% of the loop.
  static const _keyframes = [(0.0, 0.0, 1.0), (0.08, -0.10, 1.15), (-0.10, 0.08, 0.9), (0.0, 0.0, 1.0)];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final blob = RepaintBoundary(
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            widget.color,
            widget.color.withValues(alpha: widget.color.a * 0.6),
            widget.color.withValues(alpha: 0),
          ], stops: const [0, 0.4, 1]),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _loop,
      child: blob,
      builder: (context, child) {
        final t = _loop.value * 3;
        final i = math.min(t.floor(), 2);
        final f = Curves.easeInOut.transform(t - i);
        final (x0, y0, s0) = _keyframes[i];
        final (x1, y1, s1) = _keyframes[i + 1];
        double mix(double a, double b) => a + (b - a) * f;
        return Transform.translate(
          offset: Offset(mix(x0, x1), mix(y0, y1)) * widget.size,
          child: Transform.scale(scale: mix(s0, s1), child: child),
        );
      },
    );
  }
}

/// Two faint drifting blobs and a dot grid behind the whole dashboard. Never takes touches.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => ClipRect(
          child: Stack(
            children: [
              const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _DotGridPainter()))),
              Positioned(
                top: box.maxHeight * 0.25,
                left: -96,
                child: _DriftingBlob(size: 448, color: AppColors.primary.withValues(alpha: 0.15)),
              ),
              Positioned(
                top: box.maxHeight * 0.5,
                right: -96,
                child: _DriftingBlob(size: 384, color: AppColors.accent.withValues(alpha: 0.2), startAt: 11 / 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1px brand dots every 22px at 8%, fading out over the bottom 40% of the screen.
class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 22.0;
    final fadeFrom = size.height * 0.6;
    for (var y = step / 2; y < size.height; y += step) {
      final fade = y < fadeFrom ? 1.0 : 1 - (y - fadeFrom) / (size.height - fadeFrom);
      final paint = Paint()..color = AppColors.primary.withValues(alpha: 0.08 * fade);
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ───────────────────────── Welcome banner ─────────────────────────

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.name, required this.unread});
  final String name;
  final int unread;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)));
    const buttonPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x332B2A6A), blurRadius: 16, offset: Offset(0, 8))],
      ),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned(top: -96, left: -64, child: _DriftingBlob(size: 288, color: AppColors.primary.withValues(alpha: 0.7))),
            Positioned(
              right: -40,
              bottom: -112,
              child: _DriftingBlob(size: 320, color: AppColors.accent.withValues(alpha: 0.45), seconds: 26, startAt: 7 / 26),
            ),
            Positioned(
              top: 0,
              left: box.maxWidth / 2,
              child: _DriftingBlob(size: 224, color: AppColors.coral.withValues(alpha: 0.4), seconds: 30, startAt: 15 / 30),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat('EEEE, d MMMM').format(DateTime.now()),
                          style: text.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.7), fontWeight: FontWeight.w600),
                        ),
                      ),
                      _BellButton(unread: unread),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Account',
                        onPressed: () => showAccountSheet(context),
                        padding: EdgeInsets.zero,
                        icon: AccountAvatar(context.watch<AuthController>().user?.name ?? '', size: 40),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? _greeting() : '${_greeting()}, $name',
                          style: text.headlineMedium?.copyWith(
                              color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15),
                        ),
                        const SizedBox(height: 6),
                        Text('Here is how your business is doing today.',
                            style: text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.8))),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => pushScreen(context, const ReportsScreen()),
                              icon: const Icon(LucideIcons.chartColumn, size: 18),
                              label: const Text('Reports'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.white.withValues(alpha: 0.1),
                                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                                minimumSize: const Size(0, 46),
                                padding: buttonPadding,
                                shape: buttonShape,
                                textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: () => pushScreen(context, const NewInvoiceScreen()),
                              icon: const Icon(LucideIcons.plus, size: 18),
                              label: const Text('New invoice'),
                              style: FilledButton.styleFrom(
                                foregroundColor: AppColors.ink,
                                backgroundColor: AppColors.accent,
                                minimumSize: const Size(0, 46),
                                padding: buttonPadding,
                                shape: buttonShape,
                                textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.unread});
  final int unread;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
      onPressed: () => pushScreen(context, const NotificationsScreen()),
      style: IconButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
        ),
      ),
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: AppColors.coral,
        smallSize: 9,
        child: const Icon(LucideIcons.bell, size: 22),
      ),
    );
  }
}

// ───────────────────────── Revenue chart ─────────────────────────

/// White → brand-50 wash used by the chart and upcoming cards.
const _cardWash = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xF2FFFFFF), Color(0xB3EFEEFF)], // white 95% → brand-50 70%
);

class _RevenueChart extends StatelessWidget {
  const _RevenueChart({required this.months, required this.growth, required this.currency, required this.bar});
  final List<MonthRevenue> months;
  final double? growth;
  final String currency;

  /// Animation for the i-th bar growing up from the baseline.
  final Animation<double> Function(int i) bar;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final growth = this.growth;
    final maxAmount = months.fold<double>(1, (m, r) => math.max(m, r.amount));
    String monthName(DateTime d) => DateFormat('MMM').format(d);

    return RaisedCard(
      gradient: _cardWash,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text('Revenue, last 6 months', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              if (growth != null && months.length >= 2)
                StatusBadge(
                  '${growth >= 0 ? '▲' : '▼'} ${_percent(growth)} vs ${monthName(months[months.length - 2].month)}',
                  color: (growth >= 0 ? Tone.green : Tone.red).strong,
                  background: (growth >= 0 ? Tone.green : Tone.red).soft,
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (months.isEmpty)
            const EmptyState('No revenue yet.', icon: LucideIcons.chartColumn)
          else ...[
            SizedBox(
              height: 180,
              child: Stack(
                children: [
                  // Guide lines from 22% down to the baseline, behind the bars.
                  const Positioned.fill(
                    top: 180 * 0.22,
                    child: CustomPaint(painter: _GuideLinesPainter()),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, m) in months.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _Bar(
                            label: compactMoney(m.amount, currency),
                            fraction: math.max(m.amount / maxAmount * 0.78, 0.02),
                            latest: i == months.length - 1,
                            grow: bar(i),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (i, m) in months.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Text(monthName(m.month),
                        textAlign: TextAlign.center,
                        style: text.labelMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w500)),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One month: compact amount above a bar that grows up from the baseline.
class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.fraction, required this.latest, required this.grow});
  final String label;
  final double fraction; // of the chart's height
  final bool latest;
  final Animation<double> grow;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FadeTransition(
            opacity: grow,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: latest ? AppColors.primaryDark : AppColors.muted,
                        fontWeight: FontWeight.w600,
                      )),
            ),
          ),
          const SizedBox(height: 4),
          AnimatedBuilder(
            animation: grow,
            builder: (context, child) => Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1, grow.value, 1),
              child: child,
            ),
            child: Container(
              height: box.maxHeight * fraction,
              decoration: BoxDecoration(
                color: latest ? null : AppColors.primarySoft,
                gradient: latest
                    ? const LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [AppColors.primaryDark, AppColors.primary],
                      )
                    : null,
                borderRadius: BorderRadius.circular(8),
                boxShadow: latest
                    ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 4))]
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Four faint dashed lines, evenly spaced from the top of the area to the bottom.
class _GuideLinesPainter extends CustomPainter {
  const _GuideLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.15)
      ..strokeWidth = 1;
    for (var n = 0; n < 4; n++) {
      final y = (size.height - 1) * n / 3 + 0.5;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ───────────────────────── Upcoming ─────────────────────────

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.items, required this.row});
  final List<UpcomingItem> items;

  /// Animation for the i-th row sliding in.
  final Animation<double> Function(int i) row;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return RaisedCard(
      gradient: _cardWash,
      padding: const EdgeInsets.fromLTRB(18, 8, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Upcoming', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              TextButton(
                onPressed: () => pushScreen(context, const CalendarScreen()),
                style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark),
                child: const Text('Calendar'),
              ),
            ],
          ),
          if (items.isEmpty)
            const EmptyState('Nothing due in the next 14 days.', icon: LucideIcons.calendarCheck)
          else
            for (final (i, item) in items.indexed) _Reveal(row(i), child: _UpcomingRow(item)),
        ],
      ),
    );
  }
}

/// Icon tile, label, then "Today, 14:00" / "Tomorrow" / "Friday" / "20 Oct" on the right.
class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow(this.item);
  final UpcomingItem item;

  /// Same colours as the web's calendar, so an item looks the same everywhere.
  (IconData, Color, Color) get _style => switch (item.kind) {
        'task' => (LucideIcons.listTodo, Tone.green.strong, Tone.green.faint),
        'project' => (LucideIcons.folderKanban, Tone.blue.strong, Tone.blue.faint),
        'invoice' => (LucideIcons.fileText, const Color(0xFF92400E), Tone.amber.faint), // amber-800 reads better on amber-50
        _ => (LucideIcons.calendarDays, Tone.brand.strong, Tone.brand.faint),
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (icon, color, background) = _style;

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6, right: 8),
      child: Row(
        children: [
          IconTile(icon, color: color, background: background, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Text(item.kind == 'project' ? 'Project deadline: ${item.label}' : item.label,
                style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          // Flexible: on a small phone with big text the day wraps instead of overflowing.
          Flexible(
            child: Text(
              item.time == null ? friendlyDay(item.date) : '${friendlyDay(item.date)}, ${item.time}',
              textAlign: TextAlign.end,
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
