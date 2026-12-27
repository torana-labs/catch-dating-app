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
    );
  }

  final String title;
  final DateTime first;
  final DateTime last;
  final String timezone;

  /// Null when the program has no travel timing to change.
  final ProgramTransportTiming? timing;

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

  bool sameAs(HostProgramDetailsDraft other) =>
      title.trim() == other.title.trim() &&
      sameDays(other) &&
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
    );
  }
}

/// A program's own details: its name, days and time zone, then how long
/// guests take at the airport and how their cars are grouped.
class HostProgramDetailsBody extends StatelessWidget {
  const HostProgramDetailsBody({
    super.key,
    required this.saved,
    required this.draft,
    required this.onChanged,
    required this.onFirstDay,
    required this.onLastDay,
  });

  final HostProgramDetailsDraft saved;
  final HostProgramDetailsDraft draft;
  final ValueChanged<HostProgramDetailsDraft> onChanged;
  final VoidCallback onFirstDay;
  final VoidCallback onLastDay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    CatchStepperField minutes(
      String id,
      String title,
      int value, {
      required int min,
      required int max,
      required ValueChanged<int> onChanged,
    }) => CatchStepperField(
      key: ValueKey<String>('host-programme-details-$id'),
      copy: copy,
      title: title,
      contractExemption: 'Minutes of a transportSettings timing.',
      value: value,
      min: min,
      max: max,
      decreaseSemanticLabel: l10n.hostProgramTimingFewer,
      increaseSemanticLabel: l10n.hostProgramTimingMore,
      onChanged: onChanged,
    );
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
        if (timing != null) ...[
          CatchSection(
            title: l10n.hostProgramTimingLanding,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchFieldLanes.paired(
                values: [
                  '${timing.domesticExit}',
                  '${timing.internationalExit}',
                ],
                children: [
                  minutes(
                    'domestic',
                    l10n.hostProgramTimingDomestic,
                    timing.domesticExit,
                    min: 0,
                    max: 120,
                    onChanged: (value) => onChanged(
                      draft.copyWith(
                        timing: timing.copyWith(domesticExit: value),
                      ),
                    ),
                  ),
                  minutes(
                    'international',
                    l10n.hostProgramTimingInternational,
                    timing.internationalExit,
                    min: 0,
                    max: 240,
                    onChanged: (value) => onChanged(
                      draft.copyWith(
                        timing: timing.copyWith(internationalExit: value),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramTimingCars,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchFieldLanes.paired(
                values: ['${timing.readyWait}', '${timing.groupWindow}'],
                children: [
                  minutes(
                    'wait',
                    l10n.hostProgramTimingWait,
                    timing.readyWait,
                    min: 1,
                    max: 60,
                    onChanged: (value) => onChanged(
                      draft.copyWith(timing: timing.copyWith(readyWait: value)),
                    ),
                  ),
                  minutes(
                    'window',
                    l10n.hostProgramTimingWindow,
                    timing.groupWindow,
                    min: 5,
                    max: 120,
                    onChanged: (value) => onChanged(
                      draft.copyWith(
                        timing: timing.copyWith(groupWindow: value),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
}
