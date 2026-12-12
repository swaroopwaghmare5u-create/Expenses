/// Offline-first multi-currency converter with user-editable & cached rates.
class FxConverter {
  FxConverter({Map<String, double>? initialRatesToBase, this.baseCurrency = 'INR'})
      : _ratesToBase = {
          'INR': 1.0,
          'USD': 84.50,
          'EUR': 91.20,
          'GBP': 107.40,
          'AED': 23.00,
          'SGD': 63.10,
          'JPY': 0.56,
          ...?initialRatesToBase,
        };

  String baseCurrency;
  final Map<String, double> _ratesToBase;

  Map<String, double> get rates => Map<String, double>.unmodifiable(_ratesToBase);

  void setRate(String currency, double rateToBase) {
    if (rateToBase > 0) {
      _ratesToBase[currency.toUpperCase()] = rateToBase;
    }
  }

  double rateFor(String currency) {
    final String code = currency.toUpperCase();
    if (code == baseCurrency.toUpperCase()) return 1.0;
    return _ratesToBase[code] ?? 1.0;
  }

  double toBase(double amount, String currency) => amount * rateFor(currency);

  double convert(double amount, String fromCurrency, String toCurrency) {
    if (fromCurrency.toUpperCase() == toCurrency.toUpperCase()) return amount;
    final double inBase = toBase(amount, fromCurrency);
    final double targetRate = rateFor(toCurrency);
    return targetRate == 0 ? inBase : inBase / targetRate;
  }

  static String symbolFor(String currencyCode) => switch (currencyCode.toUpperCase()) {
        'INR' => '₹',
        'USD' => '\$',
        'EUR' => '€',
        'GBP' => '£',
        'JPY' => '¥',
        'AED' => 'AED ',
        'SGD' => 'S\$',
        _ => '${currencyCode.toUpperCase()} ',
      };
}
