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
    required this.cancel,
    required this.confirm,
    required this.stepDone,
    required this.stepNow,
    required this.stepNext,
    required this.fewer,
    required this.more,
    required this.noMatches,
    required this.date,
    required this.duration,
    required this.noName,
    required this.chooseOne,
    required this.chooseDate,
    required this.chooseTime,
    required this.chooseSeveral,
    required this.keepOne,
    required this.pickUpTo,
    required this.outsideLimits,
  });

  final CatchFieldCopy field;
  final CatchSearchFieldCopy search;
  final CatchPickerCopy datePicker;
  final CatchPickerCopy timePicker;

  /// The two answers of a question whose page names neither.
  final String cancel;
  final String confirm;

  /// Where a step of a schedule stands, heard before its title.
  final String stepDone;
  final String stepNow;
  final String stepNext;

  /// What a stepper's two buttons do to what it counts: "Fewer places".
  final String Function(String label) fewer;
  final String Function(String label) more;

  /// Said by a searched list when nothing matches.
  final String noMatches;

  /// A day as a field shows it: "Sat 2 Jan 2027", or "2 Jan 2027" where its
  /// weekday says nothing.
  final String Function(DateTime day, {required bool weekday}) date;

  /// A length of time, given in minutes, in the largest unit that fits it whole: "1 day".
  final String Function(int minutes) duration;

  /// Stands in for a person whose name is not known.
  final String noName;

  /// What an empty box says when its page has nothing better: the label is
  /// right above it.
  final String chooseOne;
  final String chooseDate;
  final String chooseTime;
  final String chooseSeveral;

  /// Why the last of several choices can't be taken out.
  final String keepOne;

  /// Why one more can't be picked, given how many may be.
  final String Function(int max) pickUpTo;

  /// What a number field says about a number outside its limits, given the
  /// limits as it writes them. At least one of them is set.
  final String Function(String? min, String? max) outsideLimits;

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
      clearTooltip: _clearFieldTooltip,
    ),
    search: CatchSearchFieldCopy(
      searchLabel: 'Search',
      clearTooltip: _clearTooltip,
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
    cancel: 'Cancel',
    confirm: 'Confirm',
    stepDone: 'Done',
    stepNow: 'Now',
    stepNext: 'Next',
    fewer: _fewer,
    more: _more,
    noMatches: 'No matches',
    date: _date,
    duration: _duration,
    noName: 'No name',
    chooseOne: 'Choose one',
    chooseDate: 'Choose a date',
    chooseTime: 'Choose a time',
    chooseSeveral: 'Choose one or more',
    keepOne: 'Keep at least one.',
    pickUpTo: _pickUpTo,
    outsideLimits: _outsideLimits,
  );
}

String _fewer(String label) => 'Fewer ${label.toLowerCase()}';
String _pickUpTo(int max) => 'Pick up to $max.';
String _more(String label) => 'More ${label.toLowerCase()}';
String _duration(int minutes) {
  if (minutes > 0 && minutes % Duration.minutesPerDay == 0) {
    final days = minutes ~/ Duration.minutesPerDay;
    return days == 1 ? '1 day' : '$days days';
  }
  if (minutes > 0 && minutes % Duration.minutesPerHour == 0) {
    final hours = minutes ~/ Duration.minutesPerHour;
    return hours == 1 ? '1 hour' : '$hours hours';
  }
  if (minutes > 2 * Duration.minutesPerHour) {
    final hours = minutes ~/ Duration.minutesPerHour;
    return '$hours h ${minutes % Duration.minutesPerHour} min';
  }
  return '$minutes min';
}

String _date(DateTime day, {required bool weekday}) => [
  if (weekday) _weekdays[day.weekday - 1],
  '${day.day} ${_months[day.month - 1]} ${day.year}',
].join(' ');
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
String _outsideLimits(String? min, String? max) => switch ((min, max)) {
  (final min?, final max?) => 'Enter between $min and $max',
  (final min?, null) => 'Enter $min or more',
  (null, final max) => 'Enter $max or less',
};

String _clearFieldTooltip(String? title) => _clearTooltip(title ?? 'field');
String _clearTooltip(String label) => 'Clear $label';
String _filterCountLabel(int count) => 'Filter, $count on';
