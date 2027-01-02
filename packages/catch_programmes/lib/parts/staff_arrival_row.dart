import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What a greeter can record for a party: take it, let it go, say it is out
/// at the curb, or flag a problem. Each goes through the operations outbox
/// as a readiness observation.
enum StaffArrivalMove { claim, release, ready, disrupted }

/// The observation name the readiness command takes for [move].
String staffArrivalWireAction(StaffArrivalMove move) => switch (move) {
  StaffArrivalMove.claim => 'claim',
  StaffArrivalMove.release => 'unclaim',
  StaffArrivalMove.ready => 'markReady',
  StaffArrivalMove.disrupted => 'markDisrupted',
};

/// Whether the party is likely out by now: its flight landed, nobody follows
/// one for them, or the time they were due at the curb has passed.
bool staffArrivalDue(ArrivalsRosterRow row, {DateTime? now}) =>
    row.flightNumber == null ||
    switch (row.flightStatus) {
      TravelLegFlightStatus.landed => true,
      TravelLegFlightStatus.diverted ||
      TravelLegFlightStatus.cancelled => false,
      _ => row.curbAt?.isBefore(now ?? DateTime.now()) ?? false,
    };

/// The moves a party allows right now, most useful first. Who stands at the
/// curb knows better than a flight's last news, so "They're out" is always
/// there; it only comes later in the list for a party that is not due.
List<StaffArrivalMove> staffArrivalMoves(
  ArrivalsRosterRow row, {
  DateTime? now,
}) {
  final due = staffArrivalDue(row, now: now);
  final waits =
      row.readiness == TravelLegReadiness.expected ||
      row.readiness == TravelLegReadiness.disrupted;
  return [
    // A party with a problem isn't out yet: someone takes it first.
    if (row.readiness == TravelLegReadiness.disrupted &&
        row.claimedByDisplay == null)
      StaffArrivalMove.claim,
    if (waits && due) StaffArrivalMove.ready,
    if (row.readiness != TravelLegReadiness.disrupted &&
        row.claimedByDisplay == null)
      StaffArrivalMove.claim,
    if (waits && !due) StaffArrivalMove.ready,
    if (row.claimedByMe) StaffArrivalMove.release,
    if (row.readiness != TravelLegReadiness.disrupted &&
        row.readiness != TravelLegReadiness.arrived)
      StaffArrivalMove.disrupted,
  ];
}

/// The label a greeter reads for [move].
String staffArrivalMoveLabel(AppLocalizations l10n, StaffArrivalMove move) =>
    switch (move) {
      StaffArrivalMove.claim => l10n.hostStaffArrivalsClaim,
      StaffArrivalMove.release => l10n.hostStaffArrivalsRelease,
      StaffArrivalMove.ready => l10n.hostStaffArrivalsReady,
      StaffArrivalMove.disrupted => l10n.hostStaffArrivalsDisrupted,
    };

/// The party, how many and where they go, who has them and how they reach
/// the curb: "4 people · for Lakeview Haveli · yours".
String staffArrivalSummary(AppLocalizations l10n, ArrivalsRosterRow row) => [
  l10n.hostStaffArrivalsPeople(count: row.passengers),
  l10n.hostStaffArrivalsFor(destination: row.destinationLabel),
  if (row.luggageUnits > 0) l10n.hostStaffArrivalsBags(count: row.luggageUnits),
  ?_who(l10n, row),
].join(' · ');

/// Who has the party: "yours", or "with" a colleague.
String? _who(AppLocalizations l10n, ArrivalsRosterRow row) => row.claimedByMe
    ? l10n.hostStaffArrivalsYours
    : switch (row.claimedByDisplay) {
        final name? when name.isNotEmpty => l10n.hostStaffArrivalsWith(
          name: name,
        ),
        _ => null,
      };

/// The flight and terminal a party comes in on: "6E 2134 from DEL · T1".
String? staffArrivalFlight(AppLocalizations l10n, ArrivalsRosterRow row) {
  final flight = row.flightNumber;
  if (flight == null) return null;
  return [
    if (row.originIata case final origin?)
      l10n.hostStaffArrivalsFlightFrom(flight: flight, origin: origin)
    else
      flight,
    if (row.arrivalTerminal case final terminal?)
      l10n.hostStaffArrivalsTerminal(terminal: terminal),
  ].join(' · ');
}

/// What the flight is doing, in a word.
String staffArrivalFlightStatus(AppLocalizations l10n, ArrivalsRosterRow row) =>
    switch (row.unavailableReason) {
      TimingUnavailableReason.diverted => l10n.hostStaffArrivalsDiverted,
      TimingUnavailableReason.cancelled => l10n.hostStaffArrivalsCancelled,
      _ => switch (row.flightStatus) {
        TravelLegFlightStatus.landed => l10n.hostStaffArrivalsLanded,
        TravelLegFlightStatus.delayed => l10n.hostStaffArrivalsLate,
        TravelLegFlightStatus.diverted => l10n.hostStaffArrivalsDiverted,
        TravelLegFlightStatus.cancelled => l10n.hostStaffArrivalsCancelled,
        TravelLegFlightStatus.enroute ||
        TravelLegFlightStatus.scheduled => l10n.hostStaffArrivalsOnTime,
        TravelLegFlightStatus.unknown => l10n.hostStaffArrivalsNoEstimate,
      },
    };

/// One party on the greeter's roster: at the curb with who has them, or still
/// landing with their time and flight. The row's button is the party's next
/// move; tapping the row opens every move. Handing a party back is only
/// there, so a second tap on Take never undoes the first.
class StaffArrivalRow extends StatelessWidget {
  const StaffArrivalRow({
    super.key,
    required this.row,
    required this.onMove,
    required this.onOpen,
    this.queued,
    this.blocked = false,
    this.busy = false,
    this.now,
  });

  final ArrivalsRosterRow row;

  /// Replaces the phone's clock, which says who is due.
  final DateTime? now;

  /// The latest change this phone holds for the party, if any.
  final ProgramOperationOutboxStatus? queued;

  /// The party takes no new move until its saved change is sent or looked at.
  final bool blocked;

  /// The last move is still being saved.
  final bool busy;
  final ValueChanged<StaffArrivalMove> onMove;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The row offers "They're out" only to who is due; the sheet always does.
    final move = staffArrivalMoves(row, now: now)
        .where(
          (move) =>
              move != StaffArrivalMove.ready || staffArrivalDue(row, now: now),
        )
        .firstOrNull;
    final status = staffArrivalFlightStatus(l10n, row);
    final left =
        row.readiness == TravelLegReadiness.dispatched ||
        row.readiness == TravelLegReadiness.arrived;
    final landing = !left && row.readiness != TravelLegReadiness.ready;
    final wrong =
        row.needsAttention || row.flightStatus == TravelLegFlightStatus.delayed;
    return CatchPersonRow(
      name: row.partyTitle,
      support: landing
          ? [
              if (row.curbAt case final at?)
                AppTimeFormatters.time(at.toLocal()),
              ?row.flightNumber,
              l10n.hostStaffArrivalsPeople(count: row.passengers),
              if (!wrong) status,
              ?_who(l10n, row),
              l10n.hostStaffArrivalsFor(destination: row.destinationLabel),
            ].join(' · ')
          : staffArrivalSummary(l10n, row),
      badge:
          staffQueuedBadge(l10n, queued) ??
          (landing && wrong
              ? CatchIndexRowBadge(
                  label: status,
                  tone: row.needsAttention
                      ? CatchBadgeTone.danger
                      : CatchBadgeTone.warning,
                )
              : null),
      onTap: onOpen,
      value: left ? l10n.hostStaffDispatchSent : null,
      action:
          left ||
              move != StaffArrivalMove.claim && move != StaffArrivalMove.ready
          ? null
          : CatchRowEndAction(
              label: staffArrivalMoveLabel(l10n, move!),
              busy: busy,
              onPressed: blocked ? null : () => onMove(move),
            ),
    );
  }
}

/// A change this phone holds and the server has not taken, as a badge; null
/// when there is none.
CatchIndexRowBadge? staffQueuedBadge(
  AppLocalizations l10n,
  ProgramOperationOutboxStatus? queued,
) => switch (queued) {
  null => null,
  ProgramOperationOutboxStatus.needsReview => CatchIndexRowBadge(
    label: l10n.hostStaffRefused,
    tone: CatchBadgeTone.danger,
    icon: CatchIcons.offline,
  ),
  ProgramOperationOutboxStatus.pending => CatchIndexRowBadge(
    label: l10n.hostStaffNotSent,
    tone: CatchBadgeTone.warning,
    icon: CatchIcons.offline,
  ),
};
