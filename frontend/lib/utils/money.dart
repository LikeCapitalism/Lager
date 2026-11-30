import 'dart:ui';

class Currency {
  const Currency(
    this.code,
    this.symbol,
    this.name, {
    this.suffix = false,
    this.decimals = 2,
    this.group = ',',
    this.decimal = '.',
  });

  final String code;
  final String symbol;
  final String name;
  final bool suffix;
  final int decimals;
  final String group;
  final String decimal;

  String format(int cents) {
    final negative = cents < 0;
    final absolute = cents.abs();
    final divisor = decimals == 0 ? 1 : 100;
    final whole = (absolute ~/ divisor).toString();
    final grouped = whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => group,
    );
    final fraction = decimals == 0
        ? ''
        : '$decimal${(absolute % 100).toString().padLeft(2, '0')}';
    final number = '${negative ? '-' : ''}$grouped$fraction';
    return suffix ? '$number $symbol' : '$symbol$number';
  }

  static const all = [
    Currency('EUR', '€', 'Euro', suffix: true, group: '.', decimal: ','),
    Currency('USD', r'$', 'US Dollar'),
    Currency('GBP', '£', 'British Pound'),
    Currency('CHF', 'CHF', 'Swiss Franc', suffix: true, group: "'"),
    Currency('JPY', '¥', 'Japanese Yen', decimals: 0),
    Currency('CAD', r'CA$', 'Canadian Dollar'),
    Currency('AUD', r'A$', 'Australian Dollar'),
    Currency(
      'PLN',
      'zł',
      'Polish Złoty',
      suffix: true,
      group: ' ',
      decimal: ',',
    ),
    Currency(
      'SEK',
      'kr',
      'Swedish Krona',
      suffix: true,
      group: ' ',
      decimal: ',',
    ),
    Currency(
      'NOK',
      'kr',
      'Norwegian Krone',
      suffix: true,
      group: ' ',
      decimal: ',',
    ),
    Currency(
      'DKK',
      'kr.',
      'Danish Krone',
      suffix: true,
      group: '.',
      decimal: ',',
    ),
    Currency(
      'CZK',
      'Kč',
      'Czech Koruna',
      suffix: true,
      group: ' ',
      decimal: ',',
    ),
    Currency('TRY', '₺', 'Turkish Lira', group: '.', decimal: ','),
    Currency('INR', '₹', 'Indian Rupee'),
    Currency('CNY', '¥', 'Chinese Yuan'),
    Currency('KRW', '₩', 'South Korean Won', decimals: 0),
    Currency('BRL', r'R$', 'Brazilian Real', group: '.', decimal: ','),
    Currency('MXN', r'MX$', 'Mexican Peso'),
    Currency('SGD', r'S$', 'Singapore Dollar'),
    Currency('ZAR', 'R', 'South African Rand', group: ' '),
  ];

  static Currency of(String code) => all.firstWhere(
    (c) => c.code == code,
    orElse: () => Currency(code, code, code, suffix: true),
  );

  static const _local = {
    'CH': 'CHF',
    'LI': 'CHF',
    'GB': 'GBP',
    'US': 'USD',
    'CA': 'CAD',
    'AU': 'AUD',
    'JP': 'JPY',
    'PL': 'PLN',
    'SE': 'SEK',
    'NO': 'NOK',
    'DK': 'DKK',
    'CZ': 'CZK',
    'TR': 'TRY',
    'IN': 'INR',
    'CN': 'CNY',
    'KR': 'KRW',
    'BR': 'BRL',
    'MX': 'MXN',
    'SG': 'SGD',
    'ZA': 'ZAR',
    'DE': 'EUR',
    'AT': 'EUR',
    'FR': 'EUR',
    'IT': 'EUR',
    'ES': 'EUR',
    'NL': 'EUR',
    'BE': 'EUR',
    'IE': 'EUR',
    'PT': 'EUR',
    'FI': 'EUR',
    'GR': 'EUR',
    'LU': 'EUR',
    'SK': 'EUR',
    'SI': 'EUR',
    'EE': 'EUR',
    'LV': 'EUR',
    'LT': 'EUR',
    'HR': 'EUR',
    'MT': 'EUR',
    'CY': 'EUR',
  };

  static const _europe = ['EUR', 'CHF', 'GBP', 'USD', 'PLN'];
  static const _americas = ['USD', 'CAD', 'MXN', 'BRL', 'EUR'];
  static const _asiaPacific = ['USD', 'JPY', 'CNY', 'AUD', 'SGD'];
  static const _global = ['USD', 'EUR', 'GBP', 'JPY', 'CHF'];

  static List<Currency> suggested([Locale? locale]) {
    final country = (locale ?? PlatformDispatcher.instance.locale).countryCode;
    final local = _local[country];
    final region = switch (local) {
      'EUR' ||
      'CHF' ||
      'GBP' ||
      'PLN' ||
      'SEK' ||
      'NOK' ||
      'DKK' ||
      'CZK' ||
      'TRY' => _europe,
      'USD' || 'CAD' || 'MXN' || 'BRL' => _americas,
      'JPY' || 'CNY' || 'KRW' || 'INR' || 'AUD' || 'SGD' => _asiaPacific,
      _ => _global,
    };
    final codes = <String>{?local, ...region}.take(5);
    return [for (final code in codes) of(code)];
  }
}
