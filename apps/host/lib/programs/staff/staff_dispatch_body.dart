import 'package:catch_host_app/programs/staff/staff_dispatch_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The dispatcher's desk in board order: the line on how cars are
/// suggested, the parties the plan could not place, then each suggested car
/// with its parties and Dispatch.
class StaffDispatchBody extends StatelessWidget {
  const StaffDispatchBody({
    super.key,
    required this.state,
    required this.busy,
    required this.onDispatch,
    required this.onRetry,
    this.notices,
  });

  final StaffDispatchState state;

  /// A command is on its way; Dispatch waits.
  final bool busy;
  final ValueChanged<TransportGroupSuggestion> onDispatch;

  /// Reads again whatever failed: the cars, the arrivals or the access.
  final VoidCallback onRetry;
  final Widget? notices;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case StaffDispatchStatus.loading:
        return CatchPageBody.screen(
          gap: CatchPageBodyGap.tight,
          children: [
            ?notices,
            const CatchSkeleton.page(CatchSkeletonBlock.cards),
          ],
        );
      case StaffDispatchStatus.error:
        return CatchPageBody.screen(
          body: CatchLocalizedErrorState(
            state.error ?? state.status,
            title: l10n.loadFailedTheCars,
            onRetry: onRetry,
          ),
          children: [?notices],
        );
      case StaffDispatchStatus.content:
        break;
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: state.cars.isNotEmpty
          ? null
          : CatchEmptyState.because(
              CatchEmptyReason.allClear(
                title: l10n.hostStaffDispatchEmptyTitle,
                message: l10n.emptyCarsBody,
              ),
              icon: CatchIcons.success,
            ),
      children: [
        CatchText(l10n.hostStaffDispatchIntro, tone: CatchTextTone.secondary),
        ?notices,
        if (state.unplaced.isNotEmpty)
          CatchNotice.inline(
            key: const ValueKey<String>('staff-dispatch-unplaced'),
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.warning,
            title: l10n.hostStaffDispatchUnplacedTitle(
              count: state.unplaced.length,
            ),
            body: {
              for (final reason in state.unplaced)
                switch (reason) {
                  TransportUnassignedReason.missingTime =>
                    l10n.hostStaffDispatchReasonTime,
                  TransportUnassignedReason.noSuitableVehicle =>
                    l10n.hostStaffDispatchReasonVehicle,
                  TransportUnassignedReason.missingScope =>
                    l10n.hostStaffDispatchReasonScope,
                },
            }.join(' '),
          ),
        // A car goes out against who is at the curb and what this person may
        // send, so with either missing it says which, and Dispatch waits.
        if (state.missing case final missing? when state.cars.isNotEmpty)
          CatchSection.failed(
            key: const ValueKey<String>('staff-dispatch-missing'),
            message: switch (missing) {
              StaffDispatchMissing.arrivals => l10n.loadFailedArrivals,
              StaffDispatchMissing.access => l10n.loadFailedYourAccess,
            },
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          ),
        for (final car in state.cars)
          StaffDispatchCarCard(
            group: car.group,
            parties: car.parties,
            seats: car.seats,
            onDispatch: busy || car.sent || state.missing != null
                ? null
                : () => onDispatch(car.group),
          ),
      ],
    );
  }
}
