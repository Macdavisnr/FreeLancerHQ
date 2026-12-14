import '../../core/api_client.dart';
import '../../core/format.dart';

/// Mirrors src/types/client.ts. totalBilled / outstanding are in the home currency.
class Client {
  Client({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.company,
    required this.address,
    required this.notes,
    required this.archived,
    required this.activeProjects,
    required this.totalBilled,
    required this.outstanding,
    required this.invoiceCount,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final String company;
  final String address;
  final String notes;
  final bool archived;
  final int activeProjects;
  final double totalBilled;
  final double outstanding;
  final int invoiceCount;

  factory Client.fromJson(Map<String, dynamic> j) => Client(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        email: j['email'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        company: j['company'] as String? ?? '',
        address: j['address'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        archived: j['archived'] as bool? ?? false,
        activeProjects: (j['activeProjects'] as num?)?.toInt() ?? 0,
        totalBilled: toDouble(j['totalBilled']),
        outstanding: toDouble(j['outstanding']),
        invoiceCount: (j['invoiceCount'] as num?)?.toInt() ?? 0,
      );
}

class ClientInput {
  ClientInput({required this.name, required this.email, this.phone = '', this.company = '', this.address = '', this.notes = ''});
  final String name, email, phone, company, address, notes;

  Map<String, dynamic> toJson() =>
      {'name': name, 'email': email, 'phone': phone, 'company': company, 'address': address, 'notes': notes};
}

class ClientApi {
  ClientApi(this._api);
  final ApiClient _api;

  Future<List<Client>> list() async {
    final data = await _api.get('/clients');
    return [for (final c in data['clients'] as List) Client.fromJson(c as Map<String, dynamic>)];
  }

  Future<Client> get(String id) async =>
      Client.fromJson((await _api.get('/clients/$id'))['client'] as Map<String, dynamic>);

  Future<Client> create(ClientInput input) async =>
      Client.fromJson((await _api.post('/clients', input.toJson()))['client'] as Map<String, dynamic>);

  Future<Client> update(String id, ClientInput input) async =>
      Client.fromJson((await _api.put('/clients/$id', input.toJson()))['client'] as Map<String, dynamic>);
}
