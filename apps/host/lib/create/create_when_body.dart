import 'dart:math' as math;

import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_saved_places.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/maps/map_preview.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The days the strip shows before the calendar takes over.
const createDayRailLength = 21;

/// Step two in board order: the date head and three weeks of days, Starts
/// and Ends side by side, the place on a map, and how to find the host. An
/// organizer with saved places can start from one, and a new place can be
/// kept for next time.
///
/// Editing a saved event names the place as guests see it, shows the date
/// and times read-only once bookings lock them, and checks that a new start
/// is still ahead.
class CreateWhenBody extends StatelessWidget {
  const CreateWhenBody({
    super.key,
    required this.state,
    required this.today,
    required this.onDate,
    required this.onPickDate,
    required this.onStart,
    required this.onEnd,
    required this.onMultiDay,
    required this.onEndDate,
    required this.onPlace,
    required this.onDirections,
    this.onRepeat,
    this.onPlaceName,
    this.onSavedPlaces,
    this.onSavePlace,
    this.showTitle = false,
    this.enableNetworkTiles = true,
  });

  final CreateFlowState state;

  /// The first day of the strip.
  final DateTime today;
  final ValueChanged<DateTime> onDate;
  final VoidCallback onPickDate;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  /// Whether the event ends on a later date than it starts.
  final ValueChanged<bool> onMultiDay;

  /// Picks that date; asked only of an event over more than one day.
  final VoidCallback onEndDate;
  final VoidCallback onPlace;
  final ValueChanged<String> onDirections;

  /// Every week on this weekday; null hides the switch.
  final ValueChanged<bool>? onRepeat;

  /// The place's name as guests see it; null hides the field.
  final ValueChanged<String>? onPlaceName;

  /// Choose from the organizer's saved places; null hides the row.
  final VoidCallback? onSavedPlaces;

  /// Keep the picked place for next time.
  final VoidCallback? onSavePlace;
  final bool showTitle;

  /// False draws the map's no-network fallback (previews and captures).
  final bool enableNetworkTiles;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final draft = state.draft;
    final problems = state.problems;
    final picked = DateTime.tryParse(draft.eventLocalDate ?? '');
    final days = [
      for (var i = 0; i < createDayRailLength; i++)
        DateTime(today.year, today.month, today.day + i),
    ];
    final month = DateFormat.MMM(locale);
    final weekday = DateFormat.E(locale);
    final start = createClock(draft.eventLocalStartTime, locale);
    final end = createEndClock(
      draft.eventLocalStartTime,
      draft.durationMinutes,
      locale,
      // The end date has a field of its own.
      date: state.multiDay ? null : picked,
    );
    final ends = createEndDates(draft);
    final lat = draft.startingPointLat;
    final lng = draft.startingPointLng;
    final place = draft.meetingPoint;
    final placed = place != null && lat != null && lng != null;
    final edit = state.edit;
    final locked = state.locked;
    final scheduleLocked = edit?.scheduleLocked ?? false;
    final repeats = onRepeat != null && picked != null && state.eventId != null;
    final placeSave = onSavePlace == null ? null : state.placeSave;
    final offersSaved = state.hasSavedPlaces && onSavedPlaces != null;
    return CatchFormScope(
      limits: createFieldLimits,
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          if (showTitle)
            CatchText(
              l10n.hostCreateStepTitle(step: CreateStep.when.name),
              variant: CatchTextVariant.displaySection,
            ),
          if (scheduleLocked)
            // A saved event's date and times once bookings lock them; the
            // page's first notice says why.
            CatchSection(
              key: const ValueKey<String>('create-locked-schedule'),
              children: [
                CatchFactRow(
                  label: edit!.event.shortDateLabel,
                  value: edit.event.timeRangeLabel,
                ),
              ],
            )
          else ...[
            CatchSection(
              dividers: CatchSectionPlacement.none,
              children: [
                CatchControlField(
                  label: month.format(days.first) == month.format(days.last)
                      ? l10n.hostCreateDateSingle(
                          date: month.format(days.first),
                        )
                      : l10n.hostCreateDateRange(
                          from: month.format(days.first),
                          to: month.format(days.last),
                        ),
                  error: problems.contains(CreateProblem.date)
                      ? l10n.hostCreateDateNeeded
                      : problems.contains(CreateProblem.schedule)
                      ? l10n.hostsEventEditInvalidSchedule
                      : null,
                  child: CatchStack(
                    children: [
                      CatchRail(
                        label: l10n.hostCreateDates,
                        // Days widen with large text; the strip scrolls.
                        itemWidth:
                            48 *
                            math.max(
                              1,
                              MediaQuery.textScalerOf(context).scale(1),
                            ),
                        wrap: CatchRailMode.never,
                        children: [
                          for (final day in days)
                            CatchChoiceTile(
                              key: ValueKey<String>('create-day-${day.day}'),
                              variant: CatchChoiceTileVariant.day,
                              contract: CatchContractConstraints
                                  .createPrivateEventSetupCallablePayloadBasicsLocalDate,
                              title: weekday.format(day),
                              subtitle: '${day.day}',
                              selected: picked != null && _sameDay(picked, day),
                              onTap: locked ? null : () => onDate(day),
                            ),
                        ],
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: CatchButton(
                          key: const ValueKey<String>('create-pick-date'),
                          label: l10n.hostCreatePickDate,
                          variant: CatchButtonVariant.quiet,
                          leading: CatchIcon(CatchIcons.date),
                          onPressed: locked ? null : onPickDate,
                        ),
                      ),
                    ],
                  ),
                ),
                // Merged, so a screen reader hears each time and opens its
                // picker from the one control.
                CatchFieldLanes.paired(
                  values: [
                    start ?? l10n.hostCreateStartsEmpty,
                    end ?? l10n.hostCreateEndsEmpty,
                  ],
                  children: [
                    MergeSemantics(
                      child: CatchField.input(
                        key: const ValueKey<String>('create-starts'),
                        copy: copy,
                        title: l10n.hostCreateStarts,
                        inputHint: l10n.hostCreateStartsEmpty,
                        emptyValueText: l10n.hostCreateStartsEmpty,
                        contractExemption: _timeExemption,
                        initialValue: start ?? '',
                        inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                        onTap: onStart,
                        errorText: problems.contains(CreateProblem.start)
                            ? l10n.hostCreateStartNeeded
                            : null,
                        states: {if (locked) WidgetState.disabled},
                      ),
                    ),
                    MergeSemantics(
                      child: CatchField.input(
                        key: const ValueKey<String>('create-ends'),
                        copy: copy,
                        title: l10n.hostCreateEnds,
                        inputHint: l10n.hostCreateEndsEmpty,
                        emptyValueText: l10n.hostCreateEndsEmpty,
                        contractExemption: _timeExemption,
                        initialValue: end ?? '',
                        inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                        onTap: onEnd,
                        // The end is measured from the start.
                        states: {
                          if (locked || start == null) WidgetState.disabled,
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (repeats || ends != null)
              CatchSection(
                children: [
                  if (repeats)
                    CatchSettingRow(
                      key: const ValueKey<String>('create-repeat-weekly'),
                      title: l10n.hostCreateRepeatOn(
                        weekday: DateFormat.EEEE(locale).format(picked),
                      ),
                      support: l10n.hostCreateRepeatBody,
                      value: state.repeatWeekly,
                      contractExemption:
                          'Sets up the weekly series when the event publishes.',
                      onChanged: onRepeat,
                    ),
                  if (ends != null)
                    CatchSettingRow(
                      key: const ValueKey<String>('create-multi-day'),
                      title: l10n.hostCreateMultiDay,
                      support: l10n.hostCreateMultiDayBody(
                        days:
                            BusinessRules.eventMaxDurationMinutes ~/
                            Duration.minutesPerDay,
                      ),
                      value: state.multiDay,
                      contractExemption:
                          'Asks for an end date, saved as the event\'s length.',
                      onChanged: locked ? null : onMultiDay,
                    ),
                ],
              ),
            if (ends != null && state.multiDay)
              CatchPickerField(
                key: const ValueKey<String>('create-end-date'),
                label: l10n.hostCreateEndDateField,
                text: AppTimeFormatters.weekdayDayMonth(ends.now),
                icon: CatchIcons.date,
                onOpen: locked ? null : onEndDate,
              ),
          ],
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchPickerField(
                key: const ValueKey<String>('create-place'),
                label: l10n.hostCreateWhere,
                // An edit names the place in a field of its own.
                text: !placed
                    ? null
                    : onPlaceName == null
                    ? [place, ?draft.meetingLocationAddress].join('\n')
                    : draft.meetingLocationAddress ?? place,
                placeholder: l10n.hostCreatePickPlace,
                icon: CatchIcons.location,
                onOpen: locked ? null : onPlace,
                error: problems.contains(CreateProblem.place)
                    ? l10n.hostCreatePlaceNeeded
                    : null,
              ),
              if (placed)
                AspectRatio(
                  aspectRatio: 21 / 9,
                  child: MapPreview(
                    coordinate: LocationCoordinate(lat, lng),
                    fallbackLabel: l10n.hostCreateOnTheMap(place: place),
                    enableNetworkTiles: enableNetworkTiles,
                  ),
                ),
            ],
          ),
          if (offersSaved || placeSave != null)
            CatchSection(
              more: placeSave == null || placeSave == CreatePlaceSave.saved
                  ? null
                  : CatchSectionMore(
                      key: const ValueKey<String>('create-save-place'),
                      label: l10n.hostCreateSavePlace,
                      onPressed: onSavePlace!,
                      status: placeSave == CreatePlaceSave.saving
                          ? CatchButtonStatus.loading
                          : CatchButtonStatus.idle,
                      error: switch (state.placeSaveError) {
                        final error? => appErrorMessage(
                          error,
                          l10n: l10n,
                          context: AppErrorContext.event,
                        ),
                        null => null,
                      },
                    ),
              children: [
                if (offersSaved)
                  CatchLinkRow(
                    key: const ValueKey<String>('create-saved-places'),
                    title: l10n.hostCreateSavedPlaces,
                    onTap: onSavedPlaces,
                  ),
                if (placeSave == CreatePlaceSave.saved)
                  CatchFactRow(
                    key: const ValueKey<String>('create-save-place'),
                    label: l10n.hostCreateSavePlace,
                    value: l10n.hostCreatePlaceSaved,
                  ),
              ],
            ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              if (onPlaceName != null)
                CatchTextField(
                  key: CreateEventFormKeys.meetingPoint,
                  field: CreateField.placeName,
                  label: l10n.hostsEditHostedEventScreenTitleLocationName,
                  help: l10n
                      .hostsEditHostedEventScreenHelpertextThisIsWhatAttendees,
                  example: l10n
                      .hostsEditHostedEventScreenPlaceholderEGBandstandPromenade,
                  mode: CatchTextFieldMode.name,
                  value: place ?? '',
                  onChanged: locked ? null : onPlaceName,
                  error: problems.contains(CreateProblem.placeName)
                      ? l10n.sharedValidationRequired
                      : null,
                ),
              CatchTextField.paragraph(
                key: const ValueKey<String>('create-directions'),
                field: CreateField.directions,
                label: l10n.hostCreateHowToFindYou,
                optional: true,
                lines: 2,
                value: draft.locationDetails ?? '',
                onChanged: locked ? null : onDirections,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Why the two time boxes carry no field contract.
const _timeExemption =
    'Shows the picked time; the time picker sets it, not typing.';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// A stored "HH:mm" as the locale's clock, such as 7:30 PM.
String? createClock(String? localTime, String locale) {
  final parts = localTime?.split(':');
  if (parts == null || parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return DateFormat.jm(locale).format(DateTime(2000, 1, 1, hour, minute));
}

/// The end clock, [durationMinutes] after the start. An event that runs past
/// its night names the day too, such as Sun 5:00 PM.
String? createEndClock(
  String? localTime,
  int durationMinutes,
  String locale, {
  DateTime? date,
}) {
  final start = createMinutesOf(localTime);
  if (start == null) return null;
  final from = date ?? DateTime(2000);
  final end = DateTime(
    from.year,
    from.month,
    from.day,
    0,
    start + durationMinutes,
  );
  final clock = DateFormat.jm(locale).format(end);
  return date != null && EventFormatters.endsAnotherDay(date, end)
      ? '${DateFormat.E(locale).format(end)} $clock'
      : clock;
}
