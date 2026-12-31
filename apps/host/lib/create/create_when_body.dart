import 'dart:math' as math;

import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_saved_places.dart';
import 'package:catch_kernel/business_rules.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/maps/map_preview.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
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
    final copy = catchFieldCopy(context.l10n);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final draft = state.draft;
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
    final edit = state.edit;
    final frozen = edit != null && !state.canChange;
    final scheduleLocked = edit?.scheduleLocked ?? false;
    final onPlace = frozen ? null : this.onPlace;
    final onPlaceName = this.onPlaceName;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final placeSave = state.placeSave;
    final offersSaved = state.hasSavedPlaces && onSavedPlaces != null;
    final offersSave = placeSave != null && onSavePlace != null;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        if (showTitle)
          CatchText(
            context.l10n.hostCreateStepTitle(step: CreateStep.when.name),
            variant: CatchTextVariant.displaySection,
          ),
        if (scheduleLocked)
          // A saved event's date and times once bookings lock them.
          CatchStack(
            key: const ValueKey<String>('create-locked-schedule'),
            gap: CatchStackGap.g8,
            children: [
              CatchIndexRow(
                leading: CatchIcon(CatchIcons.date),
                title: edit!.event.shortDateLabel,
                subtitle: edit.event.timeRangeLabel,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
              CatchNotice.inline(
                icon: CatchIcons.locked,
                tone: CatchNoticeTone.neutral,
                body: context
                    .l10n
                    .hostsEditHostedEventScreenTextScheduleChangesAreBlocked,
              ),
            ],
          )
        else ...[
          CatchStack(
            children: [
              // The button drops under the dates when large text leaves the
              // two no room side by side.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CatchText(
                    month.format(days.first) == month.format(days.last)
                        ? context.l10n.hostCreateDateSingle(
                            date: month.format(days.first),
                          )
                        : context.l10n.hostCreateDateRange(
                            from: month.format(days.first),
                            to: month.format(days.last),
                          ),
                    variant: CatchTextVariant.labelAction,
                  ),
                  CatchButton(
                    key: const ValueKey<String>('create-pick-date'),
                    label: context.l10n.hostCreatePickDate,
                    variant: CatchButtonVariant.quiet,
                    size: CatchButtonSize.sm,
                    leading: CatchIcon(CatchIcons.date),
                    onPressed: onPickDate,
                  ),
                ],
              ),
              CatchRail(
                label: context.l10n.hostCreateDates,
                // Days widen with large text; the strip scrolls.
                itemWidth: 48 * math.max(1, textScale),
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
                      onTap: () => onDate(day),
                    ),
                ],
              ),
              if (state.problems.contains(CreateProblem.date))
                CatchText(
                  context.l10n.hostCreateDateNeeded,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.danger,
                ),
            ],
          ),
          if (onRepeat != null && picked != null && state.eventId != null)
            CatchIndexRow(
              title: context.l10n.hostCreateRepeatOn(
                weekday: DateFormat.EEEE(locale).format(picked),
              ),
              subtitle: context.l10n.hostCreateRepeatBody,
              onTap: null,
              end: CatchRowEnd.control(
                CatchToggleInput(
                  key: const ValueKey<String>('create-repeat-weekly'),
                  value: state.repeatWeekly,
                  semanticLabel: context.l10n.hostCreateRepeat,
                  contractExemption:
                      'Sets up the weekly series when the event publishes.',
                  onChanged: onRepeat,
                ),
              ),
            ),
          // Merged, so a screen reader hears each time and opens its picker
          // from the one control.
          CatchFieldLanes.paired(
            values: [
              start ?? copy.emptyValueText(context.l10n.hostCreateStarts),
              end ?? copy.emptyValueText(context.l10n.hostCreateEnds),
            ],
            children: [
              MergeSemantics(
                child: CatchField.input(
                  key: const ValueKey<String>('create-starts'),
                  copy: copy,
                  title: context.l10n.hostCreateStarts,
                  inputHint: copy.emptyValueText(context.l10n.hostCreateStarts),
                  contractExemption: _timeExemption,
                  initialValue: start ?? '',
                  inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                  onTap: onStart,
                  errorText: state.problems.contains(CreateProblem.start)
                      ? context.l10n.hostCreateStartNeeded
                      : null,
                ),
              ),
              MergeSemantics(
                child: CatchField.input(
                  key: const ValueKey<String>('create-ends'),
                  copy: copy,
                  title: context.l10n.hostCreateEnds,
                  inputHint: copy.emptyValueText(context.l10n.hostCreateEnds),
                  contractExemption: _timeExemption,
                  initialValue: end ?? '',
                  inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                  onTap: onEnd,
                  // The end is measured from the start.
                  states: {if (start == null) WidgetState.disabled},
                ),
              ),
            ],
          ),
          if (ends != null) ...[
            CatchIndexRow(
              title: context.l10n.hostCreateMultiDay,
              subtitle: context.l10n.hostCreateMultiDayBody(
                days:
                    BusinessRules.eventMaxDurationMinutes ~/
                    Duration.minutesPerDay,
              ),
              onTap: null,
              end: CatchRowEnd.control(
                CatchToggleInput(
                  key: const ValueKey<String>('create-multi-day'),
                  value: state.multiDay,
                  semanticLabel: context.l10n.hostCreateMultiDay,
                  contractExemption:
                      'Asks for an end date, saved as the event\'s length.',
                  onChanged: onMultiDay,
                ),
              ),
            ),
            if (state.multiDay)
              CatchFieldLanes.single(
                child: MergeSemantics(
                  child: CatchField.input(
                    key: const ValueKey<String>('create-end-date'),
                    copy: copy,
                    title: context.l10n.hostCreateEndDateField,
                    contractExemption: _timeExemption,
                    initialValue: DateFormat(
                      'EEE d MMM',
                      locale,
                    ).format(ends.now),
                    inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                    onTap: onEndDate,
                  ),
                ),
              ),
          ],
          if (state.problems.contains(CreateProblem.schedule))
            CatchText(
              context.l10n.hostsEventEditInvalidSchedule,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.danger,
            ),
        ],
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              context.l10n.hostCreateWhere,
              variant: CatchTextVariant.labelAction,
            ),
            if (place != null && lat != null && lng != null) ...[
              AspectRatio(
                aspectRatio: 21 / 9,
                child: MapPreview(
                  coordinate: LocationCoordinate(lat, lng),
                  fallbackLabel: context.l10n.hostCreateOnTheMap(place: place),
                  enableNetworkTiles: enableNetworkTiles,
                ),
              ),
              CatchIndexRow(
                key: const ValueKey<String>('create-place'),
                title: onPlaceName == null
                    ? place
                    : draft.meetingLocationAddress ?? place,
                subtitle: onPlaceName == null
                    ? draft.meetingLocationAddress
                    : null,
                density: CatchIndexRowSize.compact,
                onTap: onPlace,
                end: onPlace == null
                    ? const CatchRowEnd.none()
                    : const CatchRowEnd.opens(),
              ),
            ] else
              CatchFieldLanes.single(
                child: CatchField.action(
                  key: const ValueKey<String>('create-place'),
                  copy: copy,
                  title: context.l10n.hostCreatePickPlace,
                  icon: CatchIcons.location,
                  onTap: onPlace,
                  errorText: state.problems.contains(CreateProblem.place)
                      ? context.l10n.hostCreatePlaceNeeded
                      : null,
                ),
              ),
            if (offersSaved || offersSave)
              CatchFieldLanes.divided(
                children: [
                  if (offersSaved)
                    CatchField.action(
                      key: const ValueKey<String>('create-saved-places'),
                      copy: copy,
                      title: context.l10n.hostCreateSavedPlaces,
                      icon: CatchIcons.bookmark,
                      onTap: onSavedPlaces,
                    ),
                  if (offersSave)
                    CatchField.action(
                      key: const ValueKey<String>('create-save-place'),
                      copy: copy,
                      title: placeSave == CreatePlaceSave.saved
                          ? context.l10n.hostCreatePlaceSaved
                          : context.l10n.hostCreateSavePlace,
                      titleMaxLines: 3,
                      icon: placeSave == CreatePlaceSave.saved
                          ? CatchIcons.success
                          : CatchIcons.add,
                      onTap: placeSave == CreatePlaceSave.offered
                          ? onSavePlace
                          : null,
                    ),
                ],
              ),
            if (onPlaceName != null)
              CatchFieldLanes.single(
                // A newly picked place brings its own name.
                key: ValueKey<String>('create-place-name-$lat-$lng'),
                child: CatchField.input(
                  key: CreateEventFormKeys.meetingPoint,
                  copy: copy,
                  title:
                      context.l10n.hostsEditHostedEventScreenTitleLocationName,
                  contract: CatchContractConstraints
                      .updateEventCallablePayloadFieldsMeetingPoint,
                  initialValue: place ?? '',
                  placeholder: context
                      .l10n
                      .hostsEditHostedEventScreenPlaceholderEGBandstandPromenade,
                  helperText: context
                      .l10n
                      .hostsEditHostedEventScreenHelpertextThisIsWhatAttendees,
                  states: {if (frozen) WidgetState.disabled},
                  textCapitalization: TextCapitalization.words,
                  onChanged: onPlaceName,
                  errorText: state.problems.contains(CreateProblem.placeName)
                      ? context.l10n.hostsEditHostedEventScreenBodyRequired
                      : null,
                ),
              ),
          ],
        ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('create-directions'),
            copy: copy,
            title: context.l10n.hostCreateHowToFindYou,
            contract: CatchContractConstraints
                .updatePrivateEventDetailsCallablePayloadDetailsVenueValueNotes,
            titleMaxLines: 2,
            // At large text the box shows all its words on more lines.
            maxLines: textScale >= 1.5 ? null : 1,
            initialValue: draft.locationDetails ?? '',
            onChanged: onDirections,
            states: {if (frozen) WidgetState.disabled},
          ),
        ),
      ],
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
