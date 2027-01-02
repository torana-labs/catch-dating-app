part of '../event_success_companion_screen.dart';

/// The companion before the room opens: the guest's ticket as the one
/// spotlight, what to expect below it, and check-in in the dock once it opens.
class CompanionPaperScaffold extends StatelessWidget {
  const CompanionPaperScaffold({
    super.key,
    required this.event,
    required this.plan,
    required this.presentation,
    required this.showSelfCheckIn,
    required this.checkInClosed,
    required this.selfCheckInActionState,
    required this.onSelfCheckIn,
    this.matches,
    this.photos,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessMomentPresentation presentation;
  final bool showSelfCheckIn;
  final bool checkInClosed;
  final SelfCheckInActionState selfCheckInActionState;
  final Future<void> Function(String venueSessionToken) onSelfCheckIn;

  /// The guest's matches or stage turn, under the ticket.
  final Widget? matches;

  /// Photos the guests add, once this guest has checked in.
  final Widget? photos;

  @override
  Widget build(BuildContext context) {
    return CompanionScaffold(
      key: const ValueKey('eventSuccessCompanionPaper'),
      format: catchFormatForActivity(event.activityKind),
      dock: showSelfCheckIn
          ? CatchDock.custom(
              header: switch (selfCheckInActionState.error) {
                final error? => CatchLocalizedErrorBanner(
                  error,
                  title: context.l10n.dashboardCheckInFailed,
                  context: AppErrorContext.event,
                ),
                null => null,
              },
              child: CompanionSelfCheckInSection(
                event: event,
                actionState: selfCheckInActionState,
                onSelfCheckIn: onSelfCheckIn,
              ),
            )
          : null,
      body: CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          // Matches keep their own time; no step of the run of show counts.
          if (matches == null) CompanionPaperNavigationRow(plan: plan),
          EventGuestTicket(event: event, codeSize: CatchQrImageSize.lg),
          ?matches,
          CompanionExpectationSection(
            event: event,
            plan: plan,
            checkInClosed: checkInClosed,
          ),
          ?photos,
          if (!showSelfCheckIn)
            if (presentation.privacyLine case final privacyLine?)
              CompanionPrivacySection(text: privacyLine),
        ],
      ),
    );
  }
}

/// Where the event stands: the run of show as a segmented meter and the step
/// count beside it. The bar above names the companion.
class CompanionPaperNavigationRow extends StatelessWidget {
  const CompanionPaperNavigationRow({super.key, required this.plan});

  final EventSuccessPlan plan;

  @override
  Widget build(BuildContext context) {
    final totalSteps = math.max(1, plan.playbook.runOfShow.length);
    final activeStep = (plan.activeStepIndex + 1).clamp(1, totalSteps);
    final stepLabel = context.l10n
        .eventSuccessEventSuccessCompanionSharedTextPadleftTotalsteps(
          padLeft: activeStep,
          totalSteps: totalSteps,
        );
    return CatchStack(
      direction: CatchStackDirection.row,
      align: CatchStackAlign.center,
      children: [
        Expanded(
          child: CompanionPaperProgressIndicator(
            active: activeStep,
            total: totalSteps,
            label: stepLabel,
          ),
        ),
        CatchText(
          stepLabel,
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
          numeric: true,
        ),
      ],
    );
  }
}

class CompanionPaperProgressIndicator extends StatelessWidget {
  const CompanionPaperProgressIndicator({
    super.key,
    required this.active,
    required this.total,
    this.label = '',
  });

  final int active;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final count = total.clamp(1, 13);
    return CatchMeter(
      value: active.clamp(0, count),
      max: count,
      label: label,
      variant: CatchMeterVariant.segments,
      color: CatchMeterColor.format,
    );
  }
}

/// What to expect tonight, one row each.
class CompanionExpectationSection extends StatelessWidget {
  const CompanionExpectationSection({
    super.key,
    required this.event,
    required this.plan,
    required this.checkInClosed,
  });

  final Event event;
  final EventSuccessPlan plan;
  final bool checkInClosed;

  @override
  Widget build(BuildContext context) {
    final items = _paperExpectationItems(
      l10n: context.l10n,
      event: event,
      plan: plan,
      checkInClosed: checkInClosed,
    );
    return CatchSection(
      title:
          context.l10n.eventSuccessEventSuccessCompanionSharedLabelWhatToExpect,
      children: [
        for (final item in items) CatchFactRow(label: item, value: null),
      ],
    );
  }
}

/// Who can see the guest's guide.
class CompanionPrivacySection extends StatelessWidget {
  const CompanionPrivacySection({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) =>
      CatchNotice.inline(body: text, icon: CatchIcons.locked);
}

class CompanionSelfCheckInSection extends StatelessWidget {
  const CompanionSelfCheckInSection({
    super.key,
    required this.event,
    required this.actionState,
    required this.onSelfCheckIn,
  });

  final Event event;
  final SelfCheckInActionState actionState;
  final Future<void> Function(String venueSessionToken) onSelfCheckIn;

  @override
  Widget build(BuildContext context) {
    return CatchButton(
      label:
          context.l10n.eventSuccessEventSuccessCompanionSharedLabelIMHereCheck,
      leading: CatchIcon(CatchIcons.location),
      status: (actionState.isCheckingIn)
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle,
      onPressed: () => unawaited(_scanAndCheckIn(context)),
      fullWidth: true,
    );
  }

  Future<void> _scanAndCheckIn(BuildContext context) async {
    final venueSessionToken = await showCatchBottomSheet<String>(
      context: context,
      builder: (context) => EventCheckInQrScannerSheet(eventId: event.id),
    );
    if (venueSessionToken != null && context.mounted) {
      try {
        await onSelfCheckIn(venueSessionToken);
      } on Object {
        // The notice over the button says why.
      }
    }
  }
}
