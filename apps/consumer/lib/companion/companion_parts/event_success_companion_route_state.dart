part of '../event_success_companion_screen.dart';

/// The guide while there is none to show: still loading, not loaded, or why
/// this guest has none and the one way on. The bar names the event as soon as
/// it is known.
class CompanionUnavailableState extends StatelessWidget {
  const CompanionUnavailableState({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final EventSuccessCompanionRouteState state;
  final VoidCallback onRetry;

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
                EventSuccessCompanionRouteReason.noBooking => CatchIcons.ticket,
                EventSuccessCompanionRouteReason.notReady => CatchIcons.time,
              },
              title: message.title,
              message: message.message,
              actions: [
                CatchButton(
                  label: switch (message.reason) {
                    EventSuccessCompanionRouteReason.eventNotFound =>
                      l10n.sharedActionFindEvents,
                    EventSuccessCompanionRouteReason.signedOut =>
                      l10n.coreAppErrorMessageVisiblecopySignIn,
                    EventSuccessCompanionRouteReason.noBooking ||
                    EventSuccessCompanionRouteReason.notReady =>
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
