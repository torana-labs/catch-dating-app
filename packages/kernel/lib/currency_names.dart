// copy:allow-file(Canonical proper-noun currency catalog)

/// What each supported currency is called in a language the app speaks, as
/// Unicode CLDR 48 names it. A language the app adds needs its own names here.
const _currencyNames = <String, Map<String, String>>{
  'en': {
    'INR': 'Indian Rupee',
    'NPR': 'Nepalese Rupee',
    'AUD': 'Australian Dollar',
    'USD': 'US Dollar',
    'CAD': 'Canadian Dollar',
    'NZD': 'New Zealand Dollar',
    'SGD': 'Singapore Dollar',
    'GBP': 'British Pound',
    'EUR': 'Euro',
    'AED': 'United Arab Emirates Dirham',
    'JPY': 'Japanese Yen',
    'KRW': 'South Korean Won',
  },
};

/// The languages [currencyNamesIn] has names for.
Set<String> get currencyNameLanguages => _currencyNames.keys.toSet();

/// Every supported currency's name by its code, in [languageCode] or else in
/// English.
Map<String, String> currencyNamesIn(String languageCode) =>
    _currencyNames[languageCode] ?? _currencyNames['en']!;
