import 'package:flutter/foundation.dart';

/// A currency as a field shows it: its code, its sign, how many decimal places
/// its smallest coin makes, and how its digits group.
@immutable
class CatchCurrency {
  const CatchCurrency({
    required this.code,
    required this.symbol,
    this.decimals = 2,
    this.lakhs = false,
  });

  final String code;
  final String symbol;
  final int decimals;

  /// Whether digits group the Indian way, 1,48,000, and not 148,000.
  final bool lakhs;

  @override
  bool operator ==(Object other) =>
      other is CatchCurrency &&
      other.code == code &&
      other.symbol == symbol &&
      other.decimals == decimals &&
      other.lakhs == lakhs;

  @override
  int get hashCode => Object.hash(code, symbol, decimals, lakhs);
}
