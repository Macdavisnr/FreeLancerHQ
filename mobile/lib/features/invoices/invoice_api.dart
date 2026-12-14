import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';

enum InvoiceStatus {
  draft('draft', 'Draft', AppColors.muted, Color(0xFFEBEBF3)),
  sent('sent', 'Sent', Color(0xFF4338CA), Color(0xFFECEBFF)),
  paid('paid', 'Paid', AppColors.green, AppColors.greenSoft),
  overdue('overdue', 'Overdue', AppColors.red, AppColors.redSoft);

  const InvoiceStatus(this.api, this.label, this.color, this.background);
  final String api;
  final String label;
  final Color color;
  final Color background;

  static InvoiceStatus parse(String? s) => values.firstWhere((v) => v.api == s, orElse: () => draft);
}

/// Mirrors src/types/invoice.ts. Amounts are in [currency]; *Base fields in the home currency.
class Invoice {
  Invoice({
    required this.id,
    required this.reference,
    required this.clientId,
    required this.clientName,
    required this.clientEmail,
    required this.projectId,
    required this.projectName,
    required this.issueDate,
    required this.dueDate,
    required this.taxRate,
    required this.subtotal,
    required this.tax,
    required this.total,
    required this.paid,
    required this.balance,
    required this.currency,
    required this.notes,
    required this.status,
    required this.publicToken,
  });

  final String id;
  final String reference;
  final String clientId;
  final String clientName;
  final String clientEmail;
  final String? projectId;
  final String? projectName;
  final DateTime issueDate;
  final DateTime dueDate;
  final double taxRate;
  final double subtotal;
  final double tax;
  final double total;
  final double paid;
  final double balance;
  final String currency;
  final String notes;
  final InvoiceStatus status;
  final String? publicToken;

  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
        id: j['id'] as String,
        reference: j['reference'] as String? ?? '',
        clientId: j['clientId'] as String,
        clientName: j['clientName'] as String? ?? '',
        clientEmail: j['clientEmail'] as String? ?? '',
        projectId: j['projectId'] as String?,
        projectName: j['projectName'] as String?,
        issueDate: parseDate(j['issueDate'] as String?) ?? today(),
        dueDate: parseDate(j['dueDate'] as String?) ?? today(),
        taxRate: toDouble(j['taxRate']),
        subtotal: toDouble(j['subtotal']),
        tax: toDouble(j['tax']),
        total: toDouble(j['total']),
        paid: toDouble(j['paid']),
        balance: toDouble(j['balance']),
        currency: j['currency'] as String? ?? 'NGN',
        notes: j['notes'] as String? ?? '',
        status: InvoiceStatus.parse(j['status'] as String?),
        publicToken: j['publicToken'] as String?,
      );
}

class InvoiceItem {
  InvoiceItem({required this.description, required this.quantity, required this.unitPrice, required this.amount});
  final String description;
  final double quantity;
  final double unitPrice;
  final double amount;

  factory InvoiceItem.fromJson(Map<String, dynamic> j) => InvoiceItem(
        description: j['description'] as String? ?? '',
        quantity: toDouble(j['quantity']),
        unitPrice: toDouble(j['unitPrice']),
        amount: toDouble(j['amount']),
      );
}

class Payment {
  Payment({required this.id, required this.amount, required this.paidOn, required this.method, required this.note});
  final String id;
  final double amount;
  final DateTime paidOn;
  final String method;
  final String note;

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
        id: j['id'] as String,
        amount: toDouble(j['amount']),
        paidOn: parseDate(j['paidOn'] as String?) ?? today(),
        method: j['method'] as String? ?? '',
        note: j['note'] as String? ?? '',
      );
}

class InvoiceDetail {
  InvoiceDetail(this.invoice, this.items, this.payments);
  final Invoice invoice;
  final List<InvoiceItem> items;
  final List<Payment> payments;

  factory InvoiceDetail.fromJson(Map<String, dynamic> j) => InvoiceDetail(
        Invoice.fromJson(j['invoice'] as Map<String, dynamic>),
        [for (final i in j['items'] as List) InvoiceItem.fromJson(i as Map<String, dynamic>)],
        [for (final p in j['payments'] as List? ?? const []) Payment.fromJson(p as Map<String, dynamic>)],
      );
}

class NewInvoiceItem {
  NewInvoiceItem({required this.description, required this.quantity, required this.unitPrice});
  final String description;
  final double quantity;
  final double unitPrice;

  Map<String, dynamic> toJson() => {'description': description, 'quantity': quantity, 'unitPrice': unitPrice};
}

class InvoiceInput {
  InvoiceInput({
    required this.clientId,
    required this.projectId,
    required this.issueDate,
    required this.dueDate,
    required this.taxRate,
    required this.currency,
    required this.notes,
    required this.items,
  });

  final String clientId;
  final String? projectId;
  final DateTime issueDate;
  final DateTime dueDate;
  final double taxRate;
  final String currency;
  final String notes;
  final List<NewInvoiceItem> items;

  Map<String, dynamic> toJson() => {
        'clientId': clientId,
        'projectId': projectId,
        'issueDate': isoDate(issueDate),
        'dueDate': isoDate(dueDate),
        'taxRate': taxRate,
        'currency': currency,
        'notes': notes,
        'items': [for (final i in items) i.toJson()],
      };
}

class InvoiceApi {
  InvoiceApi(this._api);
  final ApiClient _api;

  Future<List<Invoice>> list({String? clientId}) async {
    final data = await _api.get('/invoices', query: {'clientId': ?clientId});
    return [for (final i in data['invoices'] as List) Invoice.fromJson(i as Map<String, dynamic>)];
  }

  Future<InvoiceDetail> get(String id) async =>
      InvoiceDetail.fromJson(await _api.get('/invoices/$id') as Map<String, dynamic>);

  Future<InvoiceDetail> create(InvoiceInput input) async =>
      InvoiceDetail.fromJson(await _api.post('/invoices', input.toJson()) as Map<String, dynamic>);

  /// Marks it as sent and creates the public link. With [email], also emails the client.
  Future<InvoiceDetail> send(String id, {required bool email}) async =>
      InvoiceDetail.fromJson(await _api.post('/invoices/$id/send', {'email': email}) as Map<String, dynamic>);

  /// [amount] is in the invoice's currency.
  Future<InvoiceDetail> recordPayment(
    String id, {
    required double amount,
    required DateTime paidOn,
    required String method,
    required String note,
  }) async =>
      InvoiceDetail.fromJson(await _api.post('/invoices/$id/payments', {
        'amount': amount,
        'paidOn': isoDate(paidOn),
        'method': method,
        'note': note,
      }) as Map<String, dynamic>);
}
