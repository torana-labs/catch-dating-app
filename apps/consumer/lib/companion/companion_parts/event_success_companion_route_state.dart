part of '../event_success_companion_screen.dart';

/// The guide while there is none to show: still loading, not loaded, or why
/// this guest has none and the one way on. The bar names the event as soon as
/// it is known.
class CompanionUnavailableState extends StatelessWidget {
  const CompanionUnavailableState({
    super.key,
    required this.state,
    required this.onRetry,
    this.checkIn,
  });

  final EventSuccessCompanionRouteState state;
  final VoidCallback onRetry;

  /// Checks the guest in here while that is open and there is no guide: whether
  /// it runs, and what went wrong.
  final ({VoidCallback onPressed, bool busy, Object? error})? checkIn;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = state.event;
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: CatchDataBody<CompanionMomentLead>(
        lane: CatchPageBodySize.reading,
        data: switch ((state.error, state.message)) {
          (final error?, _) => catchDataFailed(
            context,
            error,
            failed: l10n.companionGuideFailed,
            errorContext:
                state.retryIntent == EventSuccessCompanionRetryIntent.uid
                ? AppErrorContext.auth
                : AppErrorContext.event,
            onRetry: onRetry,
          ),
          (_, final message?) => CatchData.empty(
            CatchEmptyState(
              icon: switch (message.reason) {
                EventSuccessCompanionRouteReason.eventNotFound =>
                  CatchIcons.noResults,
                EventSuccessCompanionRouteReason.signedOut => CatchIcons.person,
                EventSuccessCompanionRouteReason.noBooking ||
                EventSuccessCompanionRouteReason.canceled => CatchIcons.ticket,
                EventSuccessCompanionRouteReason.over ||
                EventSuccessCompanionRouteReason.notReady => CatchIcons.time,
                EventSuccessCompanionRouteReason.checkIn => CatchIcons.scanQr,
              },
              title: message.title,
              message: message.message,
              actions: [
                if (checkIn case final checkIn?) ...[
                  if (checkIn.error case final error?)
                    CatchLocalizedErrorBanner(
                      error,
                      title: l10n.dashboardCheckInFailed,
                      context: AppErrorContext.event,
                    ),
                  CatchButton(
                    label: l10n.dashboardEventFocusRailLabelCheckIn,
                    leading: CatchIcon(CatchIcons.scanQr),
                    status: checkIn.busy
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: checkIn.onPressed,
                  ),
                ],
                CatchButton(
                  variant: checkIn == null
                      ? CatchButtonVariant.primary
                      : CatchButtonVariant.secondary,
                  label: switch (message.reason) {
                    EventSuccessCompanionRouteReason.eventNotFound =>
                      l10n.sharedActionFindEvents,
                    EventSuccessCompanionRouteReason.signedOut =>
                      l10n.coreAppErrorMessageVisiblecopySignIn,
                    EventSuccessCompanionRouteReason.noBooking ||
                    EventSuccessCompanionRouteReason.canceled ||
                    EventSuccessCompanionRouteReason.over ||
                    EventSuccessCompanionRouteReason.notReady ||
                    EventSuccessCompanionRouteReason.checkIn =>
                      l10n.companionSeeEvent,
                  },
                  onPressed: () =>
                      continueFromCompanion(context, message.reason, event),
                ),
              ],
            ),
          ),
          _ => const CatchData.loading(),
        },
        // The shape every moment has: the card that leads, and the tile with
        // what the guest can do.
        sample: const CompanionMomentLead(
          title: CatchSkeleton.sampleRecordTitle,
          body: CatchSkeleton.sampleDescriptionText,
        ),
        sectionsBuilder: (lead) => [
          CompanionMomentSurface(
            color: event == null
                ? CatchSurfaceColor.ink
                : _companionSpotlightColor(event),
            title: lead.title,
            body: lead.body,
          ),
          const CompanionStageSurface(
            child: CatchText(
              CatchSkeleton.sampleMetadataText,
              variant: CatchTextVariant.titleRow,
            ),
          ),
        ],
      ),
    );
  }
}
