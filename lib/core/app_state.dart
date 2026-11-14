import 'package:flutter/foundation.dart';
import 'api_client.dart';

/// Screens listen to this and reload when anything is created, edited or deleted,
/// so e.g. recording a payment also updates the invoice list and the dashboard.
class DataChanges extends ChangeNotifier {
  void changed() => notifyListeners();
}

/// Account settings the whole app needs: the home currency and default payment terms.
class AppSettings extends ChangeNotifier {
  AppSettings(this._api);
  final ApiClient _api;

  String currency = 'NGN';
  int paymentTermsDays = 14;

  /// GET /api/settings -> { settings: { currency, paymentTermsDays, ... } }
  Future<void> load() async {
    try {
      final data = await _api.get('/settings');
      final s = data['settings'] as Map<String, dynamic>;
      currency = (s['currency'] as String?) ?? currency;
      paymentTermsDays = (s['paymentTermsDays'] as num?)?.toInt() ?? paymentTermsDays;
      notifyListeners();
    } on ApiException {
      // Keep the defaults; amounts still show, just maybe with the wrong symbol.
    }
  }

  /// Back to the defaults on logout, so the next account never sees this one's currency.
  void reset() {
    currency = 'NGN';
    paymentTermsDays = 14;
    notifyListeners();
  }
}
