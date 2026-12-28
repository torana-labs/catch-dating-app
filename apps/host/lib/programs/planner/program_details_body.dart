import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_platform/time/time_zone_catalog.dart';
import 'package:catch_programmes/domain/program_calendar.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_transport_timing.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What the planner is changing about a program, before it is saved.
@immutable
class HostProgramDetailsDraft {
  const HostProgramDetailsDraft({
    required this.title,
    required this.first,
    required this.last,
    required this.timezone,
    required this.timing,
    this.replyBy,
  });

  /// [program] as it is saved, its days read in its own time zone.
  factory HostProgramDetailsDraft.of(OrganizerProgramSettings program) {
    DateTime day(DateTime instant) {
      final local = programCalendarDateAtInstant(instant, program.timezone);
      return DateTime(local.year, local.month, local.day);
    }

    return HostProgramDetailsDraft(
      title: program.title,
      first: day(program.startsAt),
      last: day(program.endsAt),
      timezone: program.timezone,
      timing: ProgramTransportTiming.tryParse(program.transportSettings),
      replyBy: switch (program.replyBy) {
        final at? => day(at),
        null => null,
      },
    );
  }

  final String title;
  final DateTime first;
  final DateTime last;
  final String timezone;

  /// Null when the program has no travel timing to change.
  final ProgramTransportTiming? timing;

  /// The last day guests are asked to reply; null when none is set.
  final DateTime? replyBy;

  bool get titleReady {
    final length = title.trim().runes.length;
    return length > 0 &&
        length <=
            CatchContractConstraints
                .createOrganizerProgramCallablePayloadTitle
                .maxLength!;
  }

  bool sameDays(HostProgramDetailsDraft other) =>
      first == other.first && last == other.last && timezone == other.timezone;

  /// The date ends with the day in the program's time zone, so it changes
  /// with either.
  bool sameReplyBy(HostProgramDetailsDraft other) =>
      replyBy == other.replyBy &&
      (replyBy == null || timezone == other.timezone);

  bool sameAs(HostProgramDetailsDraft other) =>
      title.trim() == other.title.trim() &&
      sameDays(other) &&
      sameReplyBy(other) &&
      timing == other.timing;

  /// A first day after the last one takes the last one with it.
  HostProgramDetailsDraft copyWith({
    String? title,
    DateTime? first,
    DateTime? last,
    String? timezone,
    ProgramTransportTiming? timing,
  }) {
    final start = first ?? this.first;
    final end = last ?? this.last;
    return HostProgramDetailsDraft(
      title: title ?? this.title,
      first: start,
      last: end.isBefore(start) ? start : end,
      timezone: timezone ?? this.timezone,
      timing: timing ?? this.timing,
      replyBy: replyBy,
    );
  }

  /// Null removes the date.
  HostProgramDetailsDraft withReplyBy(DateTime? day) => HostProgramDetailsDraft(
    title: title,
    first: first,
    last: last,
    timezone: timezone,
    timing: timing,
    replyBy: day,
  );
}

/// A program's own details: its name, days and time zone, the day guests are
/// asked to reply by, then how long
/// guests take at the airport and how their cars are grouped.
class HostProgramDetailsBody extends StatelessWidget {
  const HostProgramDetailsBody({
    super.key,
    required this.saved,
    required this.draft,
    required this.onChanged,
    required this.onFirstDay,
    required this.onLastDay,
    required this.onReplyBy,
  });

  final HostProgramDetailsDraft saved;
  final HostProgramDetailsDraft draft;
  final ValueChanged<HostProgramDetailsDraft> onChanged;
  final VoidCallback onFirstDay;
  final VoidCallback onLastDay;
  final VoidCallback onReplyBy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final timing = draft.timing;
    return CatchPageBody.screen(
      children: [
        CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            CatchField.input(
              key: const ValueKey<String>('host-programme-details-title'),
              copy: copy,
              title: l10n.hostProgramCreateName,
              contractExemption: 'Programme title for updateOrganizerProgram.',
              maxLength: CatchContractConstraints
                  .createOrganizerProgramCallablePayloadTitle
                  .maxLength,
              initialValue: saved.title,
              textCapitalization: TextCapitalization.words,
              error: draft.title.trim().isEmpty
                  ? l10n.hostProgramCreateRequired
                  : null,
              onChanged: (title) => onChanged(draft.copyWith(title: title)),
            ),
          ],
        ),
        CatchStack(
          children: [
            CatchSection(
              children: [
                CatchIndexRow(
                  key: const ValueKey<String>('host-programme-details-first'),
                  icon: CatchIcons.date,
                  title: l10n.hostProgramCreateFirstDay,
                  end: CatchRowEnd.value(
                    AppTimeFormatters.weekdayDayMonth(draft.first),
                  ),
                  onTap: onFirstDay,
                ),
                CatchIndexRow(
                  key: const ValueKey<String>('host-programme-details-last'),
                  icon: CatchIcons.date,
                  title: l10n.hostProgramCreateLastDay,
                  end: CatchRowEnd.value(
                    AppTimeFormatters.weekdayDayMonth(draft.last),
                  ),
                  onTap: onLastDay,
                ),
              ],
            ),
            if (draft.first != saved.first || draft.last != saved.last)
              CatchText(
                l10n.hostProgramDetailsDatesNote,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            CatchField.select(
              key: const ValueKey<String>('host-programme-details-timezone'),
              copy: copy,
              title: l10n.hostProgramCreateTimezone,
              contractExemption: 'IANA time zone for updateOrganizerProgram.',
              values: ianaTimeZoneOptions(selected: draft.timezone),
              value: draft.timezone,
              itemLabelBuilder: (identifier) => [
                timeZonePlace(identifier),
                timeZoneUtcOffset(identifier, draft.first),
              ].join(' · '),
              helperText: l10n.hostProgramCreateTimezoneHelp,
              onChanged: (String? value) {
                if (value != null) onChanged(draft.copyWith(timezone: value));
              },
            ),
          ],
        ),
        CatchStack(
          children: [
            CatchSection(
              title: l10n.hostProgramDetailsReplies,
              action: draft.replyBy == null
                  ? null
                  : CatchSectionAction(
                      label: l10n.hostProgramDetailsReplyByClear,
                      onPressed: () => onChanged(draft.withReplyBy(null)),
                    ),
              children: [
                CatchIndexRow(
                  key: const ValueKey<String>('host-programme-details-reply'),
                  icon: CatchIcons.date,
                  title: l10n.hostProgramDetailsReplyBy,
                  end: CatchRowEnd.value(
                    draft.replyBy == null
                        ? l10n.hostProgramDetailsReplyByNone
                        : AppTimeFormatters.weekdayDayMonth(draft.replyBy!),
                  ),
                  onTap: onReplyBy,
                ),
              ],
            ),
            CatchText(
              l10n.hostProgramDetailsReplyByNote,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (timing != null)
          for (final (title, fields) in [
            (
              l10n.hostProgramTimingLanding,
              [
                (
                  id: 'domestic',
                  title: l10n.hostProgramTimingDomestic,
                  value: timing.domesticExit,
                  min: 0,
                  max: 120,
                  change: (int value) => timing.copyWith(domesticExit: value),
                ),
                (
                  id: 'international',
                  title: l10n.hostProgramTimingInternational,
                  value: timing.internationalExit,
                  min: 0,
                  max: 240,
                  change: (int value) =>
                      timing.copyWith(internationalExit: value),
                ),
              ],
            ),
            (
              l10n.hostProgramTimingCars,
              [
                (
                  id: 'wait',
                  title: l10n.hostProgramTimingWait,
                  value: timing.readyWait,
                  min: 1,
                  max: 60,
                  change: (int value) => timing.copyWith(readyWait: value),
                ),
                (
                  id: 'window',
                  title: l10n.hostProgramTimingWindow,
                  value: timing.groupWindow,
                  min: 5,
                  max: 120,
                  change: (int value) => timing.copyWith(groupWindow: value),
                ),
              ],
            ),
          ])
            CatchSection(
              title: title,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchFieldLanes.paired(
                  values: [for (final field in fields) '${field.value}'],
                  children: [
                    for (final field in fields)
                      CatchStepperField(
                        key: ValueKey<String>(
                          'host-programme-details-${field.id}',
                        ),
                        copy: copy,
                        title: field.title,
                        contractExemption:
                            'Minutes of a transportSettings timing.',
                        value: field.value,
                        min: field.min,
                        max: field.max,
                        decreaseSemanticLabel: l10n.hostProgramTimingFewer,
                        increaseSemanticLabel: l10n.hostProgramTimingMore,
                        onChanged: (value) => onChanged(
                          draft.copyWith(timing: field.change(value)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
      ],
    );
  }
}
