import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// How a [HostAnalyticsMetricTile] writes its value.
enum HostAnalyticsFigure {
  /// A whole count: "312".
  count,

  /// Money in minor units: whole up to 99,999 ("₹1,480"), compact from there
  /// ("₹1.48L").
  money,

  /// Money in minor units, in full: "₹12,974".
  moneyExact,

  /// A rating out of five to one decimal: "4.8".
  rating,

  /// A whole percentage: "42%".
  percent,
}

/// One analytics figure as a system stat: the caller's [label], the value,
/// and its change against the previous period as the note (up in the
/// success tone). With a [currencyCode] the value is money in minor units;
/// without one it is a count unless [figure] says otherwise. A caller's
/// [note] replaces the change, in [noteTone]; a null [value] shows a dash.
class HostAnalyticsMetricTile extends StatelessWidget {
  const HostAnalyticsMetricTile({
    super.key,
    required this.label,
    required this.value,
    this.previousValue,
    this.currencyCode,
    this.figure,
    this.note,
    this.noteTone = CatchMetricTileTone.secondary,
    this.onPress,
  });

  final String label;
  final num? value;
  final num? previousValue;
  final String? currencyCode;

  /// Null writes money when [currencyCode] is set and a count otherwise.
  final HostAnalyticsFigure? figure;
  final String? note;
  final CatchMetricTileTone noteTone;

  /// Opens what the figure is about.
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final currencyCode = this.currencyCode;
    final value = this.value;
    final figure =
        this.figure ??
        (currencyCode == null
            ? HostAnalyticsFigure.count
            : HostAnalyticsFigure.money);
    final change = note != null || value == null
        ? null
        : hostAnalyticsChangePercent(value, previousValue);
    return CatchMetricTile.stat(
      label: label,
      value: value == null
          ? '—'
          : switch (figure) {
              HostAnalyticsFigure.count => NumberFormat.decimalPattern(
                locale,
              ).format(value.round()),
              HostAnalyticsFigure.money
                  when _majorUnits(value, currencyCode).round().abs() >=
                      100000 =>
                NumberFormat.compactSimpleCurrency(
                  locale: moneyFormatLocale(locale, currencyCode),
                  name: currencyCode,
                ).format(_majorUnits(value, currencyCode)),
              HostAnalyticsFigure.money => NumberFormat.simpleCurrency(
                locale: moneyFormatLocale(locale, currencyCode),
                name: currencyCode,
                decimalDigits: 0,
              ).format(_majorUnits(value, currencyCode)),
              HostAnalyticsFigure.moneyExact => NumberFormat.simpleCurrency(
                locale: moneyFormatLocale(locale, currencyCode),
                name: currencyCode,
                decimalDigits: _isWhole(value, currencyCode) ? 0 : null,
              ).format(_majorUnits(value, currencyCode)),
              HostAnalyticsFigure.rating => NumberFormat(
                '0.0',
                locale,
              ).format(value),
              HostAnalyticsFigure.percent => NumberFormat.percentPattern(
                locale,
              ).format(value / 100),
            },
      note:
          note ??
          switch (change) {
            null => null,
            0 => l10n.hostTodayStatSame,
            > 0 => l10n.hostTodayStatUp(percent: change),
            _ => l10n.hostTodayStatDown(percent: -change),
          },
      noteTone: note != null
          ? noteTone
          : change != null && change > 0
          ? CatchMetricTileTone.success
          : CatchMetricTileTone.secondary,
      onPress: onPress,
    );
  }
}

/// The whole-percent change of [value] against [previous], or null when
/// there is no previous value to compare with.
int? hostAnalyticsChangePercent(num value, num? previous) {
  if (previous == null || previous <= 0) return null;
  return ((value - previous) / previous * 100).round();
}

bool _isWhole(num minor, String? currencyCode) =>
    minor % currencyDefinitionForCode(currencyCode).minorUnitFactor == 0;

/// [minor] in whole units of [currencyCode], by the currency's own minor
/// unit. Rupees in English still group the Indian way (₹1.48L, not ₹148K):
/// see moneyFormatLocale.
num _majorUnits(num minor, String? currencyCode) =>
    minor / currencyDefinitionForCode(currencyCode).minorUnitFactor;
