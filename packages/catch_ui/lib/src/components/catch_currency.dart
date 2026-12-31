import 'package:flutter/foundation.dart';

/// A currency as a field shows it: its code, its sign and how many decimal
/// places its smallest coin makes.
@immutable
class CatchCurrency {
  const CatchCurrency({
    required this.code,
    required this.symbol,
    this.decimals = 2,
  });

  final String code;
  final String symbol;
  final int decimals;

  @override
  bool operator ==(Object other) =>
      other is CatchCurrency &&
      other.code == code &&
      other.symbol == symbol &&
      other.decimals == decimals;

  @override
  int get hashCode => Object.hash(code, symbol, decimals);
}
