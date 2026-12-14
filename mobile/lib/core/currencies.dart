import 'dart:ui';

/// The account currencies offered at sign-up: the same set the web app suggests by country
/// (src/lib/regionCurrency.ts). The server accepts any ISO 4217 code.
const accountCurrencies = <(String code, String name)>[
  ('AED', 'UAE Dirham'), ('ARS', 'Argentine Peso'), ('AUD', 'Australian Dollar'), ('BDT', 'Bangladeshi Taka'),
  ('BRL', 'Brazilian Real'), ('CAD', 'Canadian Dollar'), ('CHF', 'Swiss Franc'), ('CLP', 'Chilean Peso'),
  ('CNY', 'Chinese Yuan'), ('COP', 'Colombian Peso'), ('CZK', 'Czech Koruna'), ('DKK', 'Danish Krone'),
  ('EGP', 'Egyptian Pound'), ('ETB', 'Ethiopian Birr'), ('EUR', 'Euro'), ('GBP', 'British Pound'),
  ('GHS', 'Ghanaian Cedi'), ('HKD', 'Hong Kong Dollar'), ('HUF', 'Hungarian Forint'), ('IDR', 'Indonesian Rupiah'),
  ('ILS', 'Israeli New Shekel'), ('INR', 'Indian Rupee'), ('JPY', 'Japanese Yen'), ('KES', 'Kenyan Shilling'),
  ('KRW', 'South Korean Won'), ('LKR', 'Sri Lankan Rupee'), ('MAD', 'Moroccan Dirham'), ('MXN', 'Mexican Peso'),
  ('MYR', 'Malaysian Ringgit'), ('NGN', 'Nigerian Naira'), ('NOK', 'Norwegian Krone'), ('NZD', 'New Zealand Dollar'),
  ('PEN', 'Peruvian Sol'), ('PHP', 'Philippine Peso'), ('PKR', 'Pakistani Rupee'), ('PLN', 'Polish Zloty'),
  ('RON', 'Romanian Leu'), ('RUB', 'Russian Ruble'), ('RWF', 'Rwandan Franc'), ('SAR', 'Saudi Riyal'),
  ('SEK', 'Swedish Krona'), ('SGD', 'Singapore Dollar'), ('THB', 'Thai Baht'), ('TRY', 'Turkish Lira'),
  ('TZS', 'Tanzanian Shilling'), ('UAH', 'Ukrainian Hryvnia'), ('UGX', 'Ugandan Shilling'), ('USD', 'US Dollar'),
  ('VND', 'Vietnamese Dong'), ('ZAR', 'South African Rand'), ('ZMW', 'Zambian Kwacha'),
];

final _byCountry = {
  'US': 'USD', 'GB': 'GBP', 'CA': 'CAD', 'AU': 'AUD', 'NZ': 'NZD', 'NG': 'NGN', 'GH': 'GHS', 'KE': 'KES', 'ZA': 'ZAR',
  'EG': 'EGP', 'TZ': 'TZS', 'UG': 'UGX', 'RW': 'RWF', 'ZM': 'ZMW', 'ET': 'ETB', 'MA': 'MAD', 'AE': 'AED', 'SA': 'SAR',
  'IL': 'ILS', 'TR': 'TRY', 'IN': 'INR', 'PK': 'PKR', 'BD': 'BDT', 'LK': 'LKR', 'JP': 'JPY', 'CN': 'CNY', 'HK': 'HKD',
  'SG': 'SGD', 'KR': 'KRW', 'TH': 'THB', 'VN': 'VND', 'MY': 'MYR', 'ID': 'IDR', 'PH': 'PHP', 'BR': 'BRL', 'MX': 'MXN',
  'AR': 'ARS', 'CO': 'COP', 'CL': 'CLP', 'PE': 'PEN', 'CH': 'CHF', 'SE': 'SEK', 'NO': 'NOK', 'DK': 'DKK', 'PL': 'PLN',
  'CZ': 'CZK', 'HU': 'HUF', 'RO': 'RON', 'UA': 'UAH', 'RU': 'RUB',
  for (final c in ['DE', 'FR', 'IT', 'ES', 'NL', 'BE', 'PT', 'IE', 'AT', 'FI', 'GR', 'LU', 'SK', 'SI', 'EE', 'LV', 'LT', 'HR', 'MT', 'CY'])
    c: 'EUR',
};

/// A starting suggestion from the phone's region setting. The person can change it.
String guessCurrency([Locale? locale]) =>
    _byCountry[(locale ?? PlatformDispatcher.instance.locale).countryCode?.toUpperCase()] ?? 'USD';
