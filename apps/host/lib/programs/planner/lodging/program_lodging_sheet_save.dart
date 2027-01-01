import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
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

  /// Picks a calendar day, kept the way the server keeps one: 2026-11-27.
  Future<String?> pickDay(String title, {String? day, String? near}) async {
    final start = DateTime.tryParse(day ?? near ?? '') ?? DateTime.now();
    final picked = await showCatchDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(start.year - 1, start.month, start.day),
      lastDate: DateTime(start.year + 2, start.month, start.day),
      copy: catchDatePickerCopy(context.l10n),
      title: title,
    );
    return picked == null
        ? null
        : DateTime.utc(
            picked.year,
            picked.month,
            picked.day,
          ).toIso8601String().substring(0, 10);
  }
}

/// 27 Nov 2026, from the day as the server keeps it.
String programLodgingDay(String day) =>
    AppTimeFormatters.monthDayYear(DateTime.parse(day));

/// Words between commas, each once.
List<String> programLodgingFeatures(String text) => {
  for (final feature in text.split(','))
    if (feature.trim().isNotEmpty) feature.trim(),
}.toList();
