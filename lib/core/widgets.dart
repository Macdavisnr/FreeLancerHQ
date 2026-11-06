import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'api_client.dart';
import 'app_state.dart';
import 'format.dart';
import 'theme.dart';

// ───────────────────────── Navigation & messages ─────────────────────────

/// Detail screens cover the bottom tab bar, so they go on the root navigator.
Future<T?> pushScreen<T>(BuildContext context, Widget screen) =>
    Navigator.of(context, rootNavigator: true).push<T>(MaterialPageRoute(builder: (_) => screen));

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void showError(BuildContext context, Object error) =>
    showMessage(context, error is ApiException ? error.message : 'Something went wrong.');

void comingSoon(BuildContext context, String what) => showMessage(context, '$what is coming soon.');

// ───────────────────────── Loading data ─────────────────────────

/// Loads data, shows a spinner / error with retry, and reloads (quietly) whenever
/// [DataChanges] fires. [builder] gets a `reload` to wire to pull-to-refresh.
class AsyncBody<T> extends StatefulWidget {
  const AsyncBody({super.key, required this.load, required this.builder, this.frame});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  /// Wraps the spinner / error on full screens, e.g. in a Scaffold with a back button.
  final Widget Function(Widget child)? frame;

  @override
  State<AsyncBody<T>> createState() => _AsyncBodyState<T>();
}

class _AsyncBodyState<T> extends State<AsyncBody<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;
  DataChanges? _changes;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final changes = context.read<DataChanges>();
    if (changes != _changes) {
      _changes?.removeListener(_reload);
      _changes = changes..addListener(_reload);
    }
  }

  @override
  void dispose() {
    _changes?.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final data = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data != null) return widget.builder(context, data, _reload);
    final frame = widget.frame ?? (Widget child) => child;
    if (_loading) return frame(const Center(child: CircularProgressIndicator()));
    return frame(ErrorRetry(
      message: _error is ApiException ? (_error as ApiException).message : 'Could not load this page.',
      onRetry: () {
        setState(() => _loading = true);
        _reload();
      },
    ));
  }
}

/// [AsyncBody.frame] for a pushed detail screen: a Scaffold with a back button.
Widget Function(Widget) detailFrame(BuildContext context, String title) =>
    (child) => Scaffold(appBar: detailAppBar(context, title), body: child);

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.hint),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        ],
      ),
    );
  }
}

// ───────────────────────── Layout ─────────────────────────

/// Side padding used on every page in the designs.
const pagePadding = EdgeInsets.symmetric(horizontal: 20);

/// The big "Invoices" / "Clients" heading at the top of a tab.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.trailing, this.leftPadding = 20});
  final String text;
  final Widget? trailing;
  final double leftPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(leftPadding, 16, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    )),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// "<  Title            [trailing]" header used on detail screens.
PreferredSizeWidget detailAppBar(BuildContext context, String title, {List<Widget> actions = const []}) {
  return AppBar(
    leading: IconButton(
      icon: const Icon(Icons.chevron_left, size: 32),
      tooltip: 'Back',
      onPressed: () => Navigator.of(context).maybePop(),
    ),
    titleSpacing: 0,
    title: Text(title),
    actions: [...actions, const SizedBox(width: 12)],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
    );
  }
}

/// White rounded card; tappable when [onTap] is set.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// The purple (or tinted) summary card at the top of Home, Invoice and Expenses.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.label,
    required this.value,
    this.footer,
    this.background = AppColors.primary,
    this.foreground = Colors.white,
  });

  final String label;
  final String value;
  final Widget? footer;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.titleMedium?.copyWith(color: foreground.withValues(alpha: 0.9), fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: text.displaySmall?.copyWith(color: foreground, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          ),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}

/// Rounded square with an icon on a pale tint (stat cards, menu rows, notifications).
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, required this.color, required this.background, this.size = 44});
  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// "Outstanding ₦420,000" card with an icon tile.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.color,
    required this.background,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, color: color, background: background),
          const SizedBox(height: 14),
          Text(label, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 22)),
          ),
        ],
      ),
    );
  }
}

/// Two widgets side by side with the design's gap.
class TwoUp extends StatelessWidget {
  const TwoUp(this.left, this.right, {super.key});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Expanded(child: left), const SizedBox(width: 12), Expanded(child: right)],
      ),
    );
  }
}

/// Small coloured label: "Sent", "Overdue", "Review"...
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, required this.color, required this.background});
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Text(label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w700)),
    );
  }
}

/// Horizontal row of pill filters: "All  Draft  Sent  Paid  Overdue".
class FilterPills<T> extends StatelessWidget {
  const FilterPills({super.key, required this.options, required this.selected, required this.onSelected});

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: pagePadding,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (value, label) = options[i];
          return ChoicePill(label: label, selected: value == selected, onTap: () => onSelected(value));
        },
      ),
    );
  }
}

class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.primary : AppColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: selected ? Colors.white : AppColors.muted,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }
}

/// Circle with initials, tinted by the name so each client keeps its colour.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 44, this.color, this.background});
  final String name;
  final double size;
  final Color? color;
  final Color? background;

  static const _palette = [
    (Color(0xFF4338CA), Color(0xFFECEBFF)),
    (AppColors.blue, AppColors.blueSoft),
    (AppColors.green, AppColors.greenSoft),
    (AppColors.amber, AppColors.amberSoft),
    (AppColors.red, AppColors.redSoft),
  ];

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _palette[name.codeUnits.fold<int>(0, (a, c) => a + c) % _palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background ?? bg, shape: BoxShape.circle),
      child: Text(initials(name),
          style: TextStyle(color: color ?? fg, fontWeight: FontWeight.w800, fontSize: size * 0.32)),
    );
  }
}

class ProgressLine extends StatelessWidget {
  const ProgressLine(this.value, {super.key});
  final double value; // 0..1

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: 8,
        color: AppColors.primary,
        backgroundColor: const Color(0xFFEBEBF3),
      ),
    );
  }
}

/// White bar pinned to the bottom with one or two buttons ("Share link" / "Record payment").
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: Color(0xFFEDEEF4))),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

/// Label above a form field ("Email", "Amount"...).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
    );
  }
}

/// A labelled field with the spacing the forms use.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [FieldLabel(label), child]),
    );
  }
}

/// A read-only field that opens a date picker, styled like the text inputs.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.value, required this.onChanged, this.hint = 'Choose a date', this.clearable = false});
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final String hint;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? today(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          suffixIcon: clearable && value != null
              ? IconButton(icon: const Icon(Icons.close), tooltip: 'Clear', onPressed: () => onChanged(null))
              : const Icon(Icons.calendar_today_outlined, size: 20, color: AppColors.muted),
        ),
        child: Text(
          value == null ? hint : longDate(value!),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: value == null ? AppColors.hint : AppColors.ink),
        ),
      ),
    );
  }
}

/// Red box for a form-level error message.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.redSoft, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 20, color: AppColors.red),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(color: AppColors.red))),
        ],
      ),
    );
  }
}

/// Dashed rounded outline ("+ Add item", "Scan receipt").
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.onTap, this.height});
  final Widget child;
  final VoidCallback? onTap;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: CustomPaint(
        painter: _DashedBorderPainter(),
        child: SizedBox(height: height, width: double.infinity, child: Center(child: child)),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCFD0DE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
