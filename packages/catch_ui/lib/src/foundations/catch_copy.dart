// copy:allow-file(The kit's plain English, held equal to the app catalog by a test)
import 'package:catch_ui/src/components/catch_field_copy.dart';
import 'package:catch_ui/src/components/catch_field_label_text.dart';
import 'package:catch_ui/src/components/catch_form_validation_copy.dart';
import 'package:catch_ui/src/components/catch_picker_copy.dart';
import 'package:catch_ui/src/components/catch_search_field_copy.dart';
import 'package:flutter/foundation.dart';

/// The standard words the kit's pieces say on every screen, in one language:
/// "Cancel" and "Saving…" on a field, "Search" in a list.
///
/// An app gives them once, at its root, through a `CatchCopyScope`. A word
/// that belongs to one screen is that screen's to pass.
@immutable
class CatchCopy {
  const CatchCopy({
    required this.field,
    required this.search,
    required this.datePicker,
    required this.timePicker,
    required this.fewer,
    required this.more,
    required this.noMatches,
    required this.date,
    required this.duration,
  });

  final CatchFieldCopy field;
  final CatchSearchFieldCopy search;
  final CatchPickerCopy datePicker;
  final CatchPickerCopy timePicker;

  /// What a stepper's two buttons do to what it counts: "Fewer places".
  final String Function(String label) fewer;
  final String Function(String label) more;

  /// Said by a searched list when nothing matches.
  final String noMatches;

  /// A day as a field shows it, such as "Sat 2 Jan 2027".
  final String Function(DateTime day) date;

  /// A length of time in the largest unit that fits it whole: "1 day".
  final String Function(Duration length) duration;

  /// What the pieces say outside every scope, as in a test or a story. It
  /// matches the app's own English word for word.
  static const english = CatchCopy(
    field: CatchFieldCopy(
      label: CatchFieldLabelTextCopy(
        optionalLabel: 'Optional',
        optionalSuffix: ' · Optional',
        optionalSemantics: _optionalSemantics,
      ),
      validation: CatchFormValidationCopy(
        requiredMessage: _requiredMessage,
        minLengthMessage: _minLengthMessage,
        maxLengthMessage: _maxLengthMessage,
        patternMessage: _patternMessage,
      ),
      cancelLabel: 'Cancel',
      doneLabel: 'Done',
      clearLabel: 'Clear',
      savingLabel: 'Saving…',
      savingSemanticLabel: 'Saving',
      savedSemanticLabel: 'Saved',
      emptyValueText: _emptyValueText,
      selectPlaceholder: _selectPlaceholder,
      clearTooltip: _clearFieldTooltip,
    ),
    search: CatchSearchFieldCopy(
      searchLabel: 'Search',
      clearTooltip: _clearTooltip,
      closeSearchLabel: 'Close search',
      filterLabel: 'Filter',
      filterCountLabel: _filterCountLabel,
    ),
    datePicker: CatchPickerCopy(
      title: 'Select date',
      cancelLabel: 'Cancel',
      doneLabel: 'Done',
    ),
    timePicker: CatchPickerCopy(
      title: 'Select time',
      cancelLabel: 'Cancel',
      doneLabel: 'Done',
    ),
    fewer: _fewer,
    more: _more,
    noMatches: 'No matches',
    date: _date,
    duration: _duration,
  );
}

String _fewer(String label) => 'Fewer ${label.toLowerCase()}';
String _more(String label) => 'More ${label.toLowerCase()}';
String _duration(Duration length) {
  final minutes = length.inMinutes;
  if (minutes > 0 && minutes % Duration.minutesPerDay == 0) {
    return length.inDays == 1 ? '1 day' : '${length.inDays} days';
  }
  if (minutes > 0 && minutes % Duration.minutesPerHour == 0) {
    return length.inHours == 1 ? '1 hour' : '${length.inHours} hours';
  }
  return '$minutes min';
}

String _date(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]} '
    '${day.year}';
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
String _optionalSemantics(String label) => '$label, optional';
String _requiredMessage(String label) => '$label is required';
String _minLengthMessage(String label, int length) =>
    '$label must be at least ${_characters(length)}';
String _maxLengthMessage(String label, int length) =>
    '$label must be ${_characters(length)} or fewer';
String _patternMessage(String label) => 'Enter a valid $label';
String _characters(int count) =>
    count == 1 ? '1 character' : '$count characters';
String _emptyValueText(String title) => 'Add ${title.trim().toLowerCase()}';
String _selectPlaceholder(String? title) {
  final name = title?.trim() ?? '';
  return name.isEmpty ? 'Select' : 'Select ${name.toLowerCase()}';
}

String _clearFieldTooltip(String? title) => _clearTooltip(title ?? 'field');
String _clearTooltip(String label) => 'Clear $label';
String _filterCountLabel(int count) => 'Filter, $count on';
