import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'invoice_api.dart';

/// (chip label, value saved in payments.method). Matches the web's options, plus Paystack.
const _methods = [('Transfer', 'Bank transfer'), ('Cash', 'Cash'), ('Card', 'Card'), ('Paystack', 'Paystack')];

/// The "Record payment" bottom sheet on an invoice.
class RecordPaymentSheet extends StatefulWidget {
  const RecordPaymentSheet({super.key, required this.invoice});
  final Invoice invoice;

  @override
  State<RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends State<RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: _plain(widget.invoice.balance));
  final _note = TextEditingController();
  DateTime _date = today();
  String _method = _methods.first.$2;
  bool _saving = false;
  String? _error;

  static String _plain(double v) => NumberFormat('#,##0.##').format(v);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<InvoiceApi>().recordPayment(
            widget.invoice.id,
            amount: double.parse(_amount.text.replaceAll(',', '')),
            paidOn: _date,
            method: _method,
            note: _note.text.trim(),
          );
      if (!mounted) return;
      context.read<DataChanges>().changed();
      Navigator.pop(context);
      showMessage(context, 'Payment recorded.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final symbol = NumberFormat.simpleCurrency(name: widget.invoice.currency).currencySymbol;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.paddingOf(context).bottom),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Record payment',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              LabeledField(
                label: 'Amount',
                child: TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: InputDecoration(prefixText: '$symbol '),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', ''));
                    if (n == null || n <= 0) return 'Enter an amount above 0.';
                    return null;
                  },
                ),
              ),
              LabeledField(label: 'Date', child: DateField(value: _date, onChanged: (d) => setState(() => _date = d ?? _date))),
              const FieldLabel('Method'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, value) in _methods)
                    ChoicePill(label: label, selected: _method == value, onTap: () => setState(() => _method = value)),
                ],
              ),
              const SizedBox(height: 18),
              LabeledField(
                label: 'Note (optional)',
                child: TextFormField(controller: _note, textCapitalization: TextCapitalization.sentences),
              ),
              if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Save payment'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
