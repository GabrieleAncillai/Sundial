/// One ISO 4217 currency offered by the account editor.
///
/// The code is what gets stored on accounts and transactions; the English name
/// is display-only helper text for the picker so it stays searchable offline.
class CurrencyInfo {
  const CurrencyInfo(this.code, this.name);

  final String code;
  final String name;
}

/// The currencies most Sundial users reach for, ordered so the common ones are
/// visible before scrolling. Any other three-letter ISO code can still be typed
/// by hand in the picker.
const List<CurrencyInfo> currencyCatalog = [
  CurrencyInfo('USD', 'US Dollar'),
  CurrencyInfo('COP', 'Colombian Peso'),
  CurrencyInfo('EUR', 'Euro'),
  CurrencyInfo('MXN', 'Mexican Peso'),
  CurrencyInfo('ARS', 'Argentine Peso'),
  CurrencyInfo('CLP', 'Chilean Peso'),
  CurrencyInfo('PEN', 'Peruvian Sol'),
  CurrencyInfo('BRL', 'Brazilian Real'),
  CurrencyInfo('GBP', 'British Pound'),
  CurrencyInfo('CAD', 'Canadian Dollar'),
  CurrencyInfo('AUD', 'Australian Dollar'),
  CurrencyInfo('JPY', 'Japanese Yen'),
  CurrencyInfo('CNY', 'Chinese Yuan'),
  CurrencyInfo('INR', 'Indian Rupee'),
  CurrencyInfo('CHF', 'Swiss Franc'),
  CurrencyInfo('SEK', 'Swedish Krona'),
  CurrencyInfo('NOK', 'Norwegian Krone'),
  CurrencyInfo('DKK', 'Danish Krone'),
  CurrencyInfo('ZAR', 'South African Rand'),
  CurrencyInfo('SGD', 'Singapore Dollar'),
  CurrencyInfo('HKD', 'Hong Kong Dollar'),
  CurrencyInfo('NZD', 'New Zealand Dollar'),
  CurrencyInfo('KRW', 'South Korean Won'),
  CurrencyInfo('KWD', 'Kuwaiti Dinar'),
  CurrencyInfo('UYU', 'Uruguayan Peso'),
  CurrencyInfo('BOB', 'Bolivian Boliviano'),
];

/// The catalog entry for [code], or null for a manually typed code the catalog
/// does not list.
CurrencyInfo? currencyInfoFor(String code) {
  final upper = code.toUpperCase();
  for (final entry in currencyCatalog) {
    if (entry.code == upper) return entry;
  }
  return null;
}
