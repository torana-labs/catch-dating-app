import 'package:catch_host_app/programs/staff/staff_arrivals_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_arrival_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The greeter's curb: one line of counts, the parties that need someone,
/// the parties at the curb and the flights still landing.
class StaffArrivalsBody extends StatelessWidget {
  const StaffArrivalsBody({
    super.key,
    required this.state,
    required this.onMove,
    required this.onOpen,
    required this.onUpdate,
    this.saving = const {},
    required this.onRetry,
    this.now,
  });

  final StaffArrivalsState state;
  final void Function(ArrivalsRosterRow row, StaffArrivalMove move) onMove;
  final ValueChanged<ArrivalsRosterRow> onOpen;

  /// Replaces the phone's clock, which says who is due.
  final DateTime? now;

  /// Puts every party where it belongs now.
  final VoidCallback onUpdate;

  /// The parties whose last move is still being saved.
  final Set<String> saving;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<StaffArrivalsState>(
      data: switch (state.status) {
        StaffArrivalsStatus.loading => const CatchData.loading(),
        StaffArrivalsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffArrivalsErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        StaffArrivalsStatus.content when state.nobodyDue => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.hostStaffArrivalsNobodyDue,
          ),
        ),
        StaffArrivalsStatus.content => CatchData.ready(state),
      },
      sample: StaffArrivalsState.sample,
      sectionsBuilder: (state) => [
        CatchText(
          l10n.hostStaffArrivalsCounts(
            curb: state.curbPeople,
            landing: state.landingPeople,
            sent: state.sent,
          ),
          tone: CatchTextTone.secondary,
        ),
        for (final place in StaffArrivalPlace.values)
          if (state.shownIn(place) case final arrivals
              when arrivals.isNotEmpty || place != StaffArrivalPlace.needsYou)
            CatchSection(
              title: switch (place) {
                StaffArrivalPlace.needsYou => l10n.hostStaffArrivalsNeedsYou,
                StaffArrivalPlace.atCurb => l10n.hostStaffArrivalsAtCurb,
                StaffArrivalPlace.landing => l10n.hostStaffArrivalsLanding,
              },
              action: place == StaffArrivalPlace.atCurb
                  ? CatchSectionAction(
                      label: state.waiting > 0
                          ? l10n.hostStaffHotelNew(count: state.waiting)
                          : l10n.hostStaffListUpdate,
                      onPressed: state.moved ? onUpdate : null,
                    )
                  : null,
              empty: place == StaffArrivalPlace.atCurb
                  ? l10n.hostStaffArrivalsAtCurbEmpty
                  : l10n.hostStaffArrivalsLandingEmpty,
              children: [
                for (final arrival in arrivals)
                  StaffArrivalRow(
                    key: ValueKey<String>('staff-arrival-${arrival.row.legId}'),
                    row: arrival.row,
                    now: now,
                    queued: arrival.queued,
                    blocked: arrival.blocked,
                    busy: saving.contains(arrival.row.legId),
                    onMove: (move) => onMove(arrival.row, move),
                    onOpen: () => onOpen(arrival.row),
                  ),
              ],
            ),
      ],
    );
  }
}
