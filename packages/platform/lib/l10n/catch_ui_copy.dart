import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';

/// The kit's standard words in [l10n]'s language. The app's root gives them to
/// every screen through one [CatchCopyScope].
///
/// One catalog gives one object, so the root can build again, as it does when
/// the connection drops, without every field on screen building with it.
CatchCopy catchCopy(AppLocalizations l10n) => _copies[l10n] ??= CatchCopy(
  field: catchFieldCopy(l10n),
  search: catchSearchFieldCopy(l10n),
  datePicker: catchDatePickerCopy(l10n),
  timePicker: catchTimePickerCopy(l10n),
  fewer: (label) => l10n.coreCatchStepperFewer(label: label.toLowerCase()),
  more: (label) => l10n.coreCatchStepperMore(label: label.toLowerCase()),
  noMatches: l10n.coreCatchSearchNoMatches,
  // Made when a date is shown: a root builds before the dates' words load.
  date: (day, {required weekday}) => [
    if (weekday) AppTimeFormatters.shortWeekday(day),
    AppTimeFormatters.monthDayYear(day),
  ].join(' '),
  duration: (minutes) {
    if (minutes > 0 && minutes % Duration.minutesPerDay == 0) {
      return l10n.coreDurationDays(count: minutes ~/ Duration.minutesPerDay);
    }
    if (minutes > 0 && minutes % Duration.minutesPerHour == 0) {
      return l10n.coreDurationHours(count: minutes ~/ Duration.minutesPerHour);
    }
    if (minutes > 2 * Duration.minutesPerHour) {
      return l10n.coreDurationHoursMinutes(
        hours: minutes ~/ Duration.minutesPerHour,
        minutes: minutes % Duration.minutesPerHour,
      );
    }
    return l10n.coreDurationMinutes(count: minutes);
  },
  noName: l10n.sharedPersonNoName,
  chooseOne: l10n.coreCatchFieldChooseOne,
  chooseDate: l10n.coreCatchFieldChooseDate,
  chooseTime: l10n.coreCatchFieldChooseTime,
  chooseSeveral: l10n.coreCatchFieldChooseSeveral,
  keepOne: l10n.coreCatchFieldKeepOne,
  pickUpTo: (max) => l10n.coreCatchFieldPickUpTo(max: max),
  outsideLimits: (min, max) => switch ((min, max)) {
    (final min?, final max?) => l10n.coreCatchFieldBetween(min: min, max: max),
    (final min?, null) => l10n.coreCatchFieldAtLeast(min: min),
    (null, final max) => l10n.coreCatchFieldAtMost(max: max ?? ''),
  },
);

final _copies = Expando<CatchCopy>();

/// Resolves field grammar and actions at the app's localization boundary.
CatchFieldCopy catchFieldCopy(AppLocalizations l10n) => CatchFieldCopy(
  label: catchFieldLabelTextCopy(l10n),
  validation: catchFormValidationCopy(l10n),
  cancelLabel: l10n.coreCatchFieldLabelCancel,
  doneLabel: l10n.coreCatchFieldLabelDone,
  clearLabel: l10n.exploreExploreScreenLabelClear,
  savingLabel: l10n.coreCatchFieldLabelSaving,
  savingSemanticLabel: l10n.coreCatchFieldSemanticSaving,
  savedSemanticLabel: l10n.coreCatchFieldSemanticSaved,
  emptyValueText: (title) {
    final label = title.trim();
    final fieldLabel = l10n.localeName.startsWith('en')
        ? label.toLowerCase()
        : label;
    return l10n.coreCatchFieldVisiblecopyAddFieldLabel(fieldLabel: fieldLabel);
  },
  clearTooltip: (title) => l10n.coreCatchFieldTooltipClearValue1(
    value1: title ?? l10n.coreCatchFieldTooltipField,
  ),
);

/// Keeps validation messages and their numeric grammar in the app catalog.
CatchFormValidationCopy catchFormValidationCopy(
  AppLocalizations l10n,
) => CatchFormValidationCopy(
  requiredMessage: (label) =>
      l10n.coreCatchFormValidationRequired(field: label),
  minLengthMessage: (label, minLength) =>
      l10n.coreCatchFormValidationMinLength(field: label, minLength: minLength),
  maxLengthMessage: (label, maxLength) =>
      l10n.coreCatchFormValidationMaxLength(field: label, maxLength: maxLength),
  patternMessage: (label) => l10n.coreCatchFormValidationPattern(field: label),
);

/// Resolves optional-field copy at the app's localization boundary.
CatchFieldLabelTextCopy catchFieldLabelTextCopy(AppLocalizations l10n) =>
    CatchFieldLabelTextCopy(
      optionalLabel: l10n.coreCatchFormFieldLabelTextOptional,
      optionalSuffix: l10n.coreCatchFieldTextOptionalSuffix,
      optionalSemantics: (label) =>
          l10n.coreCatchFormFieldLabelLabelLabelOptional(label: label),
    );

/// Resolves recovery copy without coupling shared error widgets to the app.
CatchFrameworkErrorCopy catchFrameworkErrorCopy(AppLocalizations l10n) =>
    CatchFrameworkErrorCopy(
      title: l10n.coreCatchFrameworkErrorViewTextSomethingWentWrong,
      message: l10n.coreCatchFrameworkErrorViewTextThisScreenHitA,
      debugDetailsLabel: l10n.coreCatchFrameworkErrorViewTextDeveloperDetails,
    );

/// Resolves the date picker's fixed toolbar and default-title copy.
CatchPickerCopy catchDatePickerCopy(AppLocalizations l10n) => CatchPickerCopy(
  title: l10n.coreCatchAdaptivePickerVisiblecopySelectDate,
  cancelLabel: l10n.coreCatchAdaptivePickerTextCancel,
  doneLabel: l10n.coreCatchAdaptivePickerTextDone,
);

/// Resolves the time picker's fixed toolbar and default-title copy.
CatchPickerCopy catchTimePickerCopy(AppLocalizations l10n) => CatchPickerCopy(
  title: l10n.coreCatchAdaptivePickerVisiblecopySelectTime,
  cancelLabel: l10n.coreCatchAdaptivePickerTextCancel,
  doneLabel: l10n.coreCatchAdaptivePickerTextDone,
);

/// Resolves confirmation defaults without importing the app catalog in shared UI.
CatchDialogCopy catchDialogCopy(AppLocalizations l10n) => CatchDialogCopy(
  cancelLabel: l10n.coreCatchAdaptiveDialogVisiblecopyCancel,
  confirmLabel: l10n.coreCatchAdaptiveDialogVisiblecopyConfirm,
);

/// Formats a wizard counter without coupling shared headers to app copy.
String Function(int step, int total) catchStepHeaderLabelBuilder(
  AppLocalizations l10n,
) =>
    (step, total) => l10n.coreCatchStepFlowHeaderTextStepClampedstepOfTotal(
      clampedStep: step,
      total: total,
    );

/// Resolves search defaults and action tooltips without app imports in shared UI.
CatchSearchFieldCopy catchSearchFieldCopy(AppLocalizations l10n) =>
    CatchSearchFieldCopy(
      searchLabel: l10n.sharedSearchLabel,
      clearTooltip: (placeholder) =>
          l10n.coreCatchSearchFieldTooltipClearPlaceholder(
            placeholder: placeholder,
          ),
      closeSearchLabel: l10n.coreCatchSearchFieldVisiblecopyCloseSearch,
      filterLabel: l10n.hostMessagesFilter,
      filterCountLabel: (count) => l10n.hostMessagesFilterOn(count: count),
    );
