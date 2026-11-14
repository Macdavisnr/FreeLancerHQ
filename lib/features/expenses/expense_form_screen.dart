import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'expense_api.dart';

/// Add an expense, or edit [expense].
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key, this.expense});
  final Expense? expense;

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.expense == null ? '' : NumberFormat('#,##0.##').format(widget.expense!.amount));
  late final _description = TextEditingController(text: widget.expense?.description);
  late String _category = widget.expense?.category ?? 'Software';
  late DateTime _date = widget.expense?.spentOn ?? today();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final api = context.read<ExpenseApi>();
    final amount = double.parse(_amount.text.replaceAll(',', ''));
    final description = _description.text.trim();
    try {
      final existing = widget.expense;
      if (existing == null) {
        await api.create(description: description, category: _category, amount: amount, spentOn: _date);
      } else {
        await api.update(existing.id, description: description, category: _category, amount: amount, spentOn: _date);
      }
      if (!mounted) return;
      context.read<DataChanges>().changed();
      Navigator.pop(context);
      showMessage(context, existing == null ? 'Expense saved.' : 'Expense updated.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final api = context.read<ExpenseApi>();
    final changes = context.read<DataChanges>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this expense?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.delete(widget.expense!.id);
      changes.changed();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final currency = context.watch<AppSettings>().currency;
    final symbol = NumberFormat.simpleCurrency(name: currency).currencySymbol;
    final categories = {...expenseCategories, _category}.toList();

    return Scaffold(
      appBar: detailAppBar(context, widget.expense == null ? 'Add expense' : 'Edit expense', actions: [
        if (widget.expense != null)
          IconButton(tooltip: 'Delete expense', icon: const Icon(LucideIcons.trash2), onPressed: _delete),
      ]),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (widget.expense == null) ...[
              DashedBox(
                height: 150,
                onTap: () => comingSoon(context, 'Receipt scanning'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.camera, size: 32, color: AppColors.link),
                    const SizedBox(height: 8),
                    Text('Scan receipt', style: text.titleMedium?.copyWith(color: AppColors.link, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            LabeledField(
              label: 'Amount',
              child: TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(prefixText: '$symbol '),
                validator: (v) {
                  final n = double.tryParse((v ?? '').replaceAll(',', ''));
                  return n == null || n <= 0 ? 'Enter an amount above 0.' : null;
                },
              ),
            ),
            LabeledField(
              label: 'Category',
              child: DropdownButtonFormField<String>(
                initialValue: _category,
                items: [for (final c in categories) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (c) => setState(() => _category = c ?? _category),
              ),
            ),
            LabeledField(label: 'Date', child: DateField(value: _date, onChanged: (d) => setState(() => _date = d ?? _date))),
            LabeledField(
              label: 'Description',
              child: TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'e.g. Figma subscription'),
              ),
            ),
            if (_error != null) ErrorBanner(_error!),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(children: [
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : const Text('Save expense'),
        ),
      ]),
    );
  }
}
