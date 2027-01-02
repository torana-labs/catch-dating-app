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
    required this.onRetry,
    this.notices,
  });

  final StaffArrivalsState state;
  final void Function(ArrivalsRosterRow row, StaffArrivalMove move) onMove;
  final ValueChanged<ArrivalsRosterRow> onOpen;
  final VoidCallback onRetry;

  /// The offline, unsent-work and failure notices, when any show.
  final Widget? notices;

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
      header: notices,
      sectionsBuilder: (state) => [
        CatchText(
          l10n.hostStaffArrivalsCounts(
            curb: state.curbPeople,
            landing: state.landingPeople,
            sent: state.sent,
          ),
          tone: CatchTextTone.secondary,
        ),
        if (state.needsYou.isNotEmpty)
          CatchSection(
            title: l10n.hostStaffArrivalsNeedsYou,
            children: [
              for (final arrival in state.needsYou)
                StaffArrivalRow(
                  key: ValueKey<String>('staff-arrival-${arrival.row.legId}'),
                  row: arrival.row,
                  queued: arrival.queued,
                  blocked: arrival.blocked,
                  landing: true,
                  onMove: (move) => onMove(arrival.row, move),
                  onOpen: () => onOpen(arrival.row),
                ),
            ],
          ),
        CatchSection(
          title: l10n.hostStaffArrivalsAtCurb,
          empty: l10n.hostStaffArrivalsAtCurbEmpty,
          children: [
            for (final arrival in state.atCurb)
              StaffArrivalRow(
                key: ValueKey<String>('staff-arrival-${arrival.row.legId}'),
                row: arrival.row,
                queued: arrival.queued,
                blocked: arrival.blocked,
                onMove: (move) => onMove(arrival.row, move),
                onOpen: () => onOpen(arrival.row),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostStaffArrivalsLanding,
          empty: l10n.hostStaffArrivalsLandingEmpty,
          children: [
            for (final arrival in state.landing)
              StaffArrivalRow(
                key: ValueKey<String>('staff-arrival-${arrival.row.legId}'),
                row: arrival.row,
                queued: arrival.queued,
                blocked: arrival.blocked,
                landing: true,
                onMove: (move) => onMove(arrival.row, move),
                onOpen: () => onOpen(arrival.row),
              ),
          ],
        ),
      ],
    );
  }
}
