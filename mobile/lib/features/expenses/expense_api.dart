import '../../core/api_client.dart';
import '../../core/format.dart';

/// Same list as the web's ExpenseFormPage.
const expenseCategories = ['Workspace', 'Software', 'Utilities', 'Hosting', 'Equipment', 'Marketing', 'Travel', 'Other'];

/// Mirrors src/types/expense.ts. Amounts are in the home currency.
class Expense {
  Expense({required this.id, required this.description, required this.category, required this.amount, required this.spentOn});
  final String id;
  final String description;
  final String category;
  final double amount;
  final DateTime spentOn;

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: j['id'] as String,
        description: j['description'] as String? ?? '',
        category: j['category'] as String? ?? 'Other',
        amount: toDouble(j['amount']),
        spentOn: parseDate(j['spentOn'] as String?) ?? today(),
      );
}

class ExpenseList {
  ExpenseList(this.expenses, this.monthTotal);
  final List<Expense> expenses;
  final double monthTotal;
}

class ExpenseApi {
  ExpenseApi(this._api);
  final ApiClient _api;

  Future<ExpenseList> list() async {
    final data = await _api.get('/expenses');
    return ExpenseList(
      [for (final e in data['expenses'] as List) Expense.fromJson(e as Map<String, dynamic>)],
      toDouble((data['summary'] as Map?)?['monthTotal']),
    );
  }

  Map<String, dynamic> _body(String description, String category, double amount, DateTime spentOn) =>
      {'description': description, 'category': category, 'amount': amount, 'spentOn': isoDate(spentOn)};

  Future<void> create({required String description, required String category, required double amount, required DateTime spentOn}) =>
      _api.post('/expenses', _body(description, category, amount, spentOn));

  Future<void> update(String id, {required String description, required String category, required double amount, required DateTime spentOn}) =>
      _api.put('/expenses/$id', _body(description, category, amount, spentOn));

  Future<void> delete(String id) => _api.delete('/expenses/$id');
}
