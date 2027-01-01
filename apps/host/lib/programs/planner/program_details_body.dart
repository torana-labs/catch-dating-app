import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_save_failure_notice.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/time_zone_field.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_transport_timing.dart';
import 'package:catch_ui/catch_ui.dart';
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
    DateTime day(DateTime instant) =>
        programLocalDay(instant, program.timezone);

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

enum _DetailsField { title }

final _detailsLimits = <Object, CatchFieldLimits>{
  _DetailsField.title: CatchContractConstraints
      .createOrganizerProgramCallablePayloadTitle
      .limits,
};

/// A program's own details: its name, days and time zone, the day guests are
/// asked to reply by, then how long
/// guests take at the airport and how their cars are grouped.
class HostProgramDetailsBody extends StatelessWidget {
  const HostProgramDetailsBody({
    super.key,
    required this.saved,
    required this.draft,
    required this.onChanged,
    required this.today,
    this.error,
  });

  final HostProgramDetailsDraft saved;
  final HostProgramDetailsDraft draft;
  final ValueChanged<HostProgramDetailsDraft> onChanged;

  /// The day it is where the program is.
  final DateTime today;

  /// Why the last save did not go through.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final timing = draft.timing;
    return CatchFormScope(
      limits: _detailsLimits,
      child: CatchPageBody.screen(
        children: [
          if (error case final error?) HostProgramSaveFailureNotice(error),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-details-title'),
                field: _DetailsField.title,
                label: l10n.hostProgramCreateName,
                value: draft.title,
                mode: CatchTextFieldMode.name,
                error: draft.title.trim().isEmpty
                    ? l10n.hostProgramCreateRequired
                    : null,
                onChanged: (title) => onChanged(draft.copyWith(title: title)),
              ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            footer: draft.first != saved.first || draft.last != saved.last
                ? CatchText(
                    l10n.hostProgramDetailsDatesNote,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  )
                : null,
            children: [
              CatchDateField(
                key: const ValueKey<String>('host-programme-details-first'),
                label: l10n.hostProgramCreateFirstDay,
                value: draft.first,
                // A program under way keeps the day it began.
                first: draft.first.isBefore(today) ? draft.first : today,
                last: programLastPickableDay(today),
                onChanged: (day) => onChanged(draft.copyWith(first: day)),
              ),
              CatchDateField(
                key: const ValueKey<String>('host-programme-details-last'),
                label: l10n.hostProgramCreateLastDay,
                value: draft.last,
                first: draft.first,
                last: programLastPickableDay(today),
                onChanged: (day) => onChanged(draft.copyWith(last: day)),
              ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              TimeZoneField(
                key: const ValueKey<String>('host-programme-details-timezone'),
                label: l10n.hostProgramCreateTimezone,
                value: draft.timezone,
                on: draft.first,
                help: l10n.hostProgramCreateTimezoneHelp,
                onChanged: (zone) => onChanged(draft.copyWith(timezone: zone)),
              ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchDateField(
                key: const ValueKey<String>('host-programme-details-reply'),
                label: l10n.hostProgramDetailsReplyBy,
                help: l10n.hostProgramDetailsReplyByNote,
                optional: true,
                value: draft.replyBy,
                // A date that has passed stays pickable.
                first: switch (draft.replyBy) {
                  final set? when set.isBefore(today) => set,
                  _ => today,
                },
                last: programLastPickableDay(today),
                onChanged: (day) => onChanged(draft.withReplyBy(day)),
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
      ),
    );
  }
}
