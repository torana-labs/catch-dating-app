import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/schema_contracts/contract_field_constraints.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:flutter/widgets.dart';

/// What every sheet of the room setup does with its answer: hand it to the
/// draft, close once the draft took it, and say why when it did not.
mixin ProgramLodgingSheetSave<T extends StatefulWidget> on State<T> {
  bool saving = false;
  Object? _error;

  String? get errorText => switch (_error) {
    final error? => appErrorMessage(
      error,
      l10n: context.l10n,
      context: AppErrorContext.event,
    ),
    null => null,
  };

  Future<void> save(Future<void> Function() change) async {
    setState(() {
      saving = true;
      _error = null;
    });
    try {
      await change();
      // Closed by hand meanwhile: a pop would take the page under it.
      if (mounted && (ModalRoute.isCurrentOf(context) ?? false)) {
        Navigator.of(context).pop();
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

/// 27 Nov 2026, from the day as the server keeps it.
String programLodgingDay(String day) =>
    AppTimeFormatters.monthDayYear(DateTime.parse(day));

/// The calendar day the server keeps as 2026-11-27.
DateTime? programLodgingDate(String? day) => DateTime.tryParse(day ?? '');

/// 2026-11-27, from the calendar day a person picked.
String programLodgingKey(DateTime day) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).toIso8601String().substring(0, 10);

/// The days a stay can be picked from, around [near] or today.
({DateTime first, DateTime last}) programLodgingYears(String? near) {
  final day = programLodgingDate(near) ?? DateTime.now();
  return (
    first: DateTime(day.year - 1, day.month, day.day),
    last: DateTime(day.year + 2, day.month, day.day),
  );
}

/// Words between commas, each once.
List<String> programLodgingFeatures(String text) => {
  for (final feature in text.split(','))
    if (feature.trim().isNotEmpty) feature.trim(),
}.toList();

/// Says which of the words between commas is too long for [each], or that there
/// are more than [all] takes; null when they can be saved.
String? programLodgingFeaturesError(
  AppLocalizations l10n,
  String text, {
  required CatchContractFieldConstraints all,
  required CatchContractFieldConstraints each,
}) {
  final features = programLodgingFeatures(text);
  if (features.any((feature) => feature.length > each.maxLength!)) {
    return l10n.hostProgramLodgingFeatureTooLong(count: each.maxLength!);
  }
  return features.length > all.maxItems!
      ? l10n.hostProgramLodgingTooManyFeatures(count: all.maxItems!)
      : null;
}
