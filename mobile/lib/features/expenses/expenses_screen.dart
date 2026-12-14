import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'expense_api.dart';
import 'expense_form_screen.dart';

/// Opened from the More tab (so the tab bar stays visible).
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String? _category; // null = All

  @override
  Widget build(BuildContext context) {
    final api = context.read<ExpenseApi>();
    final text = Theme.of(context).textTheme;
    final currency = context.watch<AppSettings>().currency;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      floatingActionButton: FloatingActionButton.large(
        heroTag: null,
        tooltip: 'Add expense',
        onPressed: () => pushScreen(context, const ExpenseFormScreen()),
        child: const Icon(LucideIcons.plus, size: 32),
      ),
      body: SafeArea(
        bottom: false,
        child: AsyncBody<ExpenseList>(
          load: api.list,
          builder: (context, data, reload) {
            // Categories that actually have expenses, in the usual order.
            final used = data.expenses.map((e) => e.category).toSet();
            final categories = [
              ...expenseCategories.where(used.contains),
              ...used.where((c) => !expenseCategories.contains(c)),
            ];
            final shown = _category == null ? data.expenses : data.expenses.where((e) => e.category == _category).toList();

            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  Row(
                    children: [
                      if (canPop)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: IconButton(
                            tooltip: 'Back',
                            icon: const Icon(LucideIcons.arrowLeft),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      Expanded(child: PageTitle('Expenses', leftPadding: canPop ? 0 : 20)),
                    ],
                  ),
                  Padding(
                    padding: pagePadding,
                    child: HeroCard(
                      label: 'This month',
                      value: money(data.monthTotal, currency),
                      background: AppColors.redSoft,
                      foreground: AppColors.red,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (categories.length > 1) ...[
                    FilterPills<String?>(
                      options: [(null, 'All'), for (final c in categories) (c, c)],
                      selected: _category,
                      onSelected: (c) => setState(() => _category = c),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (shown.isEmpty)
                    const EmptyState('No expenses yet. Tap + to add one.', icon: LucideIcons.receipt)
                  else
                    for (final e in shown)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                          onTap: () => pushScreen(context, ExpenseFormScreen(expense: e)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.description.isEmpty ? e.category : e.description, style: text.titleMedium),
                                    Text('${e.category} · ${shortDate(e.spentOn)}',
                                        style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                                  ],
                                ),
                              ),
                              Text(money(e.amount, currency), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
