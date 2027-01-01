import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the departures are: reading, showing, or unable to read.
enum StaffDeparturesStatus { loading, content, error }

/// The hotel's departures desk: how many leave soon, one line of counts and
/// who is leaving next with where they are.
class StaffDeparturesBody extends StatelessWidget {
  const StaffDeparturesBody({
    super.key,
    required this.status,
    required this.now,
    required this.onRetry,
    this.roster,
  });

  final StaffDeparturesStatus status;
  final ProgramDeparturesRoster? roster;
  final DateTime now;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loaded = roster;
    return CatchDataBody<ProgramDeparturesRoster>(
      data: switch (status) {
        StaffDeparturesStatus.content when loaded != null => CatchData.ready(
          loaded,
        ),
        StaffDeparturesStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffDeparturesErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        _ => const CatchData.loading(),
      },
      sample: _sample,
      sectionsBuilder: (roster) {
        final next = roster.leaving
            .where(
              (row) =>
                  row.state != ProgramDepartureState.carNotNeeded &&
                  row.leaveBy != null,
            )
            .firstOrNull;
        return [
          CatchText(
            [
              l10n.hostStaffDeparturesTitleCount(count: roster.leavingSoon),
              l10n.hostStaffDeparturesCounts(
                out: roster.checkedOut,
                late: roster.lateCheckouts,
              ),
            ].join(' · '),
            tone: CatchTextTone.secondary,
          ),
          if (roster.leaving.isEmpty ||
              roster.leaving.any((row) => row.leaveBy != null))
            CatchSection(
              title: l10n.hostStaffDeparturesLeavingNext,
              empty: l10n.hostStaffDeparturesEmpty,
              children: [
                if (roster.leaving.isNotEmpty)
                  CatchTimelineList(
                    copy: CatchTimelineListCopy(
                      done: l10n.hostRequestsStepDone,
                      current: l10n.hostStaffDeparturesNextCar,
                      next: l10n.hostRequestsStepNext,
                    ),
                    steps: [
                      for (final row in roster.leaving)
                        if (row.leaveBy case final leaveBy?)
                          _step(l10n, row, leaveBy, nextCar: row == next),
                    ],
                  ),
              ],
            ),
          if (roster.leaving.any((row) => row.leaveBy == null))
            CatchSection(
              title: l10n.hostStaffArrivalsNoEstimate,
              children: [
                for (final row in roster.leaving)
                  if (row.leaveBy == null)
                    CatchPersonRow(
                      key: ValueKey<String>('staff-departure-${row.legId}'),
                      name: row.partyLabel ?? row.guestDisplayName,
                      support: _about(l10n, row),
                      value: _state(l10n, row.state),
                    ),
              ],
            ),
        ];
      },
    );
  }

  /// When their car leaves, who, their flight and room, and where they are.
  CatchSectionStep _step(
    AppLocalizations l10n,
    ProgramDepartureRow row,
    DateTime leaveBy, {
    required bool nextCar,
  }) {
    final late =
        row.state == ProgramDepartureState.inRoom && leaveBy.isBefore(now);
    return CatchSectionStep(
      title: row.partyLabel ?? row.guestDisplayName,
      time: AppTimeFormatters.time(leaveBy),
      subtitle: [
        if (late) l10n.hostStaffArrivalsLate,
        if (nextCar) l10n.hostStaffDeparturesNextCar,
        _about(l10n, row),
      ].join(' · '),
      meta: _state(l10n, row.state),
      status: nextCar
          ? CatchSectionStepStatus.current
          : CatchSectionStepStatus.next,
      tone: late ? CatchSectionStepTone.warning : CatchSectionStepTone.neutral,
    );
  }

  static String _about(AppLocalizations l10n, ProgramDepartureRow row) => [
    ?row.flightNumber,
    if (row.roomLabel case final room?)
      l10n.hostStaffDeparturesRoom(room: room),
    l10n.hostStaffDeparturesPeople(count: row.passengers),
  ].join(' · ');

  static String _state(AppLocalizations l10n, ProgramDepartureState state) =>
      switch (state) {
        ProgramDepartureState.checkedOut => l10n.hostStaffDeparturesStateOut,
        ProgramDepartureState.carNotNeeded =>
          l10n.hostStaffDeparturesStateNoCar,
        ProgramDepartureState.left => l10n.hostStaffDeparturesStateLeft,
        ProgramDepartureState.inRoom => l10n.hostStaffDeparturesStateRoom,
      };
}

/// A roster of the usual shape, drawn grey while the real one loads.
final _sample = ProgramDeparturesRoster(
  programId: 'loading',
  hotelId: 'loading',
  hotelName: CatchSkeleton.sampleLocationText,
  generatedAt: DateTime(2026),
  rows: [
    for (var index = 0; index < 3; index++)
      ProgramDepartureRow(
        legId: 'loading-$index',
        guestDisplayName: CatchSkeleton.samplePersonName,
        partyLabel: null,
        passengers: 2,
        luggageUnits: 0,
        flightNumber: null,
        flightAt: null,
        leaveBy: DateTime(2026),
        roomLabel: null,
        state: ProgramDepartureState.inRoom,
      ),
  ],
  checkedOut: 10,
  leavingSoon: 10,
  lateCheckouts: 1,
);
