import 'package:flutter/foundation.dart';
import 'api_client.dart';

/// Screens listen to this and reload when anything is created, edited or deleted,
/// so e.g. recording a payment also updates the invoice list and the dashboard.
class DataChanges extends ChangeNotifier {
  void changed() => notifyListeners();
}

/// Everything on the Settings screen. Mirrors SETTINGS_COLUMNS in server/src/settings.ts.
class AccountSettings {
  AccountSettings.fromJson(Map<String, dynamic> json)
      : businessName = json['businessName'] as String? ?? '',
        businessEmail = json['businessEmail'] as String? ?? '',
        businessPhone = json['businessPhone'] as String? ?? '',
        businessAddress = json['businessAddress'] as String? ?? '',
        currency = json['currency'] as String? ?? 'USD',
        invoicePrefix = json['invoicePrefix'] as String? ?? 'INV-',
        paymentTermsDays = (json['paymentTermsDays'] as num?)?.toInt() ?? 14,
        invoiceNote = json['invoiceNote'] as String? ?? '',
        notifyInvoicePaid = json['notifyInvoicePaid'] as bool? ?? true,
        notifyOverdue = json['notifyOverdue'] as bool? ?? true,
        notifyWeekly = json['notifyWeekly'] as bool? ?? true,
        notifyProduct = json['notifyProduct'] as bool? ?? false,
        remindClientsOverdue = json['remindClientsOverdue'] as bool? ?? false;

  String businessName, businessEmail, businessPhone, businessAddress, currency, invoicePrefix, invoiceNote;
  int paymentTermsDays;
  bool notifyInvoicePaid, notifyOverdue, notifyWeekly, notifyProduct, remindClientsOverdue;

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'businessEmail': businessEmail,
        'businessPhone': businessPhone,
        'businessAddress': businessAddress,
        'currency': currency,
        'invoicePrefix': invoicePrefix,
        'paymentTermsDays': paymentTermsDays,
        'invoiceNote': invoiceNote,
        'notifyInvoicePaid': notifyInvoicePaid,
        'notifyOverdue': notifyOverdue,
        'notifyWeekly': notifyWeekly,
        'notifyProduct': notifyProduct,
        'remindClientsOverdue': remindClientsOverdue,
      };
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

  /// GET /api/settings for the Settings screen: every field, and whether the currency is locked
  /// (it is once the account has invoices, payments, expenses or projects).
  Future<(AccountSettings, bool currencyLocked)> fetchAll() async {
    final data = await _api.get('/settings');
    return (AccountSettings.fromJson(data['settings'] as Map<String, dynamic>), data['currencyLocked'] as bool? ?? false);
  }

  /// PUT /api/settings. Also updates the currency and terms the rest of the app uses.
  Future<(AccountSettings, bool currencyLocked)> save(AccountSettings settings) async {
    final data = await _api.put('/settings', settings.toJson());
    final saved = AccountSettings.fromJson(data['settings'] as Map<String, dynamic>);
    currency = saved.currency;
    paymentTermsDays = saved.paymentTermsDays;
    notifyListeners();
    return (saved, data['currencyLocked'] as bool? ?? false);
  }

  /// Back to the defaults on logout, so the next account never sees this one's currency.
  void reset() {
    currency = 'NGN';
    paymentTermsDays = 14;
    notifyListeners();
  }
}
