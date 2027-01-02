import 'package:catch_host_app/programs/staff/staff_dispatch_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The dispatcher's desk in board order: the line on how cars are
/// suggested, then each suggested car with its parties and Send it. A car that is sent stays where it was until
/// the person asks for the list again.
class StaffDispatchBody extends StatelessWidget {
  const StaffDispatchBody({
    super.key,
    required this.state,
    required this.onUpdate,
    required this.onDispatch,
    required this.onRetry,
  });

  final StaffDispatchState state;

  final ValueChanged<TransportGroupSuggestion> onDispatch;

  /// Puts the cars in the plan's order, without the ones that left.
  final VoidCallback onUpdate;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<StaffDispatchState>(
      data: switch (state.status) {
        StaffDispatchStatus.loading => const CatchData.loading(),
        StaffDispatchStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffDispatchErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        StaffDispatchStatus.content when state.cars.isEmpty => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.taxi,
            title: l10n.hostStaffDispatchEmptyTitle,
            message: l10n.hostStaffDispatchEmptyBody,
          ),
        ),
        StaffDispatchStatus.content => CatchData.ready(state),
      },
      sample: StaffDispatchState.sample,
      sectionsBuilder: (state) {
        final next = state.cars
            .where(
              (car) =>
                  car.stage == StaffDispatchCarStage.open &&
                  car.group.readiness == TransportGroupReadiness.ready,
            )
            .firstOrNull;
        return [
          for (final (index, car) in state.cars.indexed)
            StaffDispatchCarCard(
              // The page's title says what they are, so the first car carries
              // what asks for the list again.
              action: index > 0
                  ? null
                  : CatchSectionAction(
                      label: l10n.hostStaffListUpdate,
                      onPressed: state.moved ? onUpdate : null,
                    ),
              group: car.group,
              parties: car.parties,
              seats: car.seats,
              stage: car.stage,
              next: car == next,
              onDispatch: () => onDispatch(car.group),
            ),
          CatchText(
            l10n.hostStaffDispatchIntro,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        ];
      },
    );
  }
}

/// The parties the plan has no car for, and why. It stands over the page's
/// foot, where it moves no car as it comes.
class StaffUnplacedNotice extends StatelessWidget {
  const StaffUnplacedNotice({super.key, required this.reasons});

  /// Why each party was left out.
  final List<TransportUnassignedReason> reasons;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchNotice.inline(
      tone: CatchNoticeTone.warning,
      icon: CatchIcons.warning,
      title: l10n.hostStaffDispatchUnplacedTitle(count: reasons.length),
      body: {
        for (final reason in reasons)
          switch (reason) {
            TransportUnassignedReason.missingTime =>
              l10n.hostStaffDispatchReasonTime,
            TransportUnassignedReason.noSuitableVehicle =>
              l10n.hostStaffDispatchReasonVehicle,
            TransportUnassignedReason.missingScope =>
              l10n.hostStaffDispatchReasonScope,
          },
      }.join(' '),
    );
  }
}
