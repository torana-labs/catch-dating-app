import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Every word in [copy], with its sentences filled in.
Map<String, String?> _words(CatchCopy copy) {
  final CatchCopy(
    :field,
    :search,
    :datePicker,
    :timePicker,
    :cancel,
    :confirm,
    :stepDone,
    :stepNow,
    :stepNext,
    :fewer,
    :more,
    :noMatches,
    :date,
    :duration,
    :noName,
    :chooseOne,
    :chooseDate,
    :chooseTime,
    :chooseSeveral,
    :keepOne,
    :pickUpTo,
    :outsideLimits,
  ) = copy;
  final validation = field.validation;
  return {
    'no matches': noMatches,
    'dialog cancel': cancel,
    'dialog confirm': confirm,
    'step done': stepDone,
    'step now': stepNow,
    'step next': stepNext,
    for (var month = 1; month <= 12; month++) ...{
      'day $month': date(DateTime(2027, month, month), weekday: true),
      'birthday $month': date(DateTime(1995, month, month), weekday: false),
    },
    for (final minutes in [0, 1, 45, 60, 90, 120, 195, 1440, 1500, 2880])
      '$minutes minutes': duration(minutes),
    'fewer': fewer('Places'),
    'more': more('Places'),
    'no name': noName,
    'choose one': chooseOne,
    'choose date': chooseDate,
    'choose time': chooseTime,
    'choose several': chooseSeveral,
    'keep one': keepOne,
    'pick up to': pickUpTo(3),
    for (final (min, max) in [('1', '9'), ('1', null), (null, '9')])
      'outside $min $max': outsideLimits(min, max),
    'optional': field.label.optionalLabel,
    'optional suffix': field.label.optionalSuffix,
    'optional spoken': field.label.optionalSemantics('Name'),
    'required': validation.requiredMessage('Name'),
    for (final length in [1, 2]) ...{
      'at least $length': validation.minLengthMessage('Name', length),
      'at most $length': validation.maxLengthMessage('Name', length),
    },
    'pattern': validation.patternMessage('Name'),
    'cancel': field.cancelLabel,
    'done': field.doneLabel,
    'clear': field.clearLabel,
    'saving': field.savingLabel,
    'saving spoken': field.savingSemanticLabel,
    'saved spoken': field.savedSemanticLabel,
    'empty': field.emptyValueText(' Home City '),
    'clear field': field.clearTooltip('Name'),
    'clear nameless field': field.clearTooltip(null),
    'search': search.searchLabel,
    'clear search': search.clearTooltip('People'),
    'filter': search.filterLabel,
    for (final count in [1, 3]) 'filter $count': search.filterCountLabel(count),
    for (final (name, picker) in [
      ('date', datePicker),
      ('time', timePicker),
    ]) ...{
      '$name title': picker.title,
      '$name cancel': picker.cancelLabel,
      '$name done': picker.doneLabel,
    },
  };
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  test("the kit's own English is the app's English", () {
    expect(_words(CatchCopy.english), _words(catchCopy(AppLocalizationsEn())));
  });

  test('one catalog gives one object, so a rebuilt root rebuilds no field', () {
    final l10n = AppLocalizationsEn();
    expect(catchCopy(l10n), same(catchCopy(l10n)));
  });
}
