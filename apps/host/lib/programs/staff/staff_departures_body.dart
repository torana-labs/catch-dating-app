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
          CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText(
                l10n.hostStaffDeparturesTitleCount(count: roster.leavingSoon),
                variant: CatchTextVariant.pageTitle,
              ),
              CatchText(
                l10n.hostStaffDeparturesCounts(
                  out: roster.checkedOut,
                  late: roster.lateCheckouts,
                ),
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostStaffDeparturesLeavingNext,
            empty: l10n.hostStaffDeparturesEmpty,
            children: [
              for (final row in roster.leaving)
                StaffDepartureRow(
                  key: ValueKey<String>('staff-departure-${row.legId}'),
                  row: row,
                  now: now,
                  nextCar: row == next,
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// One departing guest: when their car leaves, who, their flight and room,
/// and where they are.
class StaffDepartureRow extends StatelessWidget {
  const StaffDepartureRow({
    super.key,
    required this.row,
    required this.now,
    this.nextCar = false,
  });

  final ProgramDepartureRow row;
  final DateTime now;

  /// Theirs is the next car to leave.
  final bool nextCar;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final late =
        row.state == ProgramDepartureState.inRoom &&
        row.leaveBy != null &&
        row.leaveBy!.isBefore(now);
    return CatchIndexRow(
      title: row.partyLabel ?? row.guestDisplayName,
      onTap: null,
      time: row.leaveBy == null ? null : AppTimeFormatters.time(row.leaveBy!),
      subtitle: [
        ?row.flightNumber,
        if (row.roomLabel case final room?)
          l10n.hostStaffDeparturesRoom(room: room),
        l10n.hostStaffDeparturesPeople(count: row.passengers),
      ].join(' · '),
      meta: nextCar ? l10n.hostStaffDeparturesNextCar : null,
      end: CatchRowEnd.value(
        switch (row.state) {
          ProgramDepartureState.checkedOut => l10n.hostStaffDeparturesStateOut,
          ProgramDepartureState.carNotNeeded =>
            l10n.hostStaffDeparturesStateNoCar,
          ProgramDepartureState.left => l10n.hostStaffDeparturesStateLeft,
          ProgramDepartureState.inRoom => l10n.hostStaffDeparturesStateRoom,
        },
        tone: late
            ? CatchIndexRowTone.warning
            : row.state == ProgramDepartureState.checkedOut
            ? CatchIndexRowTone.success
            : CatchIndexRowTone.neutral,
      ),
    );
  }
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
