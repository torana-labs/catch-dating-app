part of '../event_success_companion_screen.dart';

class CompanionSkeleton extends StatelessWidget {
  const CompanionSkeleton({super.key, this.event});

  /// Names the bar as soon as the event is known.
  final Event? event;

  @override
  Widget build(BuildContext context) {
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: const EventSuccessCompanionLoadingPageBody(),
    );
  }
}

/// The guide did not load.
class CompanionErrorState extends StatelessWidget {
  const CompanionErrorState({
    super.key,
    required this.error,
    required this.onRetry,
    this.errorContext = AppErrorContext.event,
    this.event,
  });

  final Object error;

  /// What failed: the event's guide, or the guest's sign-in.
  final AppErrorContext errorContext;
  final VoidCallback onRetry;
  final Event? event;

  @override
  Widget build(BuildContext context) {
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: CatchPageBody.screen(
        child: CatchLocalizedErrorState(
          error,
          context: errorContext,
          onRetry: onRetry,
          mode: CatchErrorStateMode.inline,
        ),
      ),
    );
  }
}

/// There is no guide to show this guest: why, and the one way on.
class CompanionEmptyState extends StatelessWidget {
  const CompanionEmptyState({
    super.key,
    required this.reason,
    required this.title,
    required this.message,
    required this.onContinue,
    this.event,
  });

  final EventSuccessCompanionRouteReason reason;
  final String title;
  final String message;

  /// Goes where the button says: see [continueFromCompanion].
  final VoidCallback onContinue;
  final Event? event;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = this.event;
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: CatchPageBody.screen(
        child: CatchEmptyState(
          icon: switch (reason) {
            EventSuccessCompanionRouteReason.eventNotFound =>
              CatchIcons.noResults,
            EventSuccessCompanionRouteReason.signedOut => CatchIcons.person,
            EventSuccessCompanionRouteReason.noBooking => CatchIcons.ticket,
            EventSuccessCompanionRouteReason.notReady => CatchIcons.time,
          },
          title: title,
          message: message,
          actions: [
            CatchButton(
              label: switch (reason) {
                EventSuccessCompanionRouteReason.eventNotFound =>
                  l10n.sharedActionFindEvents,
                EventSuccessCompanionRouteReason.signedOut =>
                  l10n.coreAppErrorMessageVisiblecopySignIn,
                EventSuccessCompanionRouteReason.noBooking ||
                EventSuccessCompanionRouteReason.notReady =>
                  l10n.companionSeeEvent,
              },
              onPressed: onContinue,
            ),
          ],
        ),
      ),
    );
  }
}

class _CompanionRouteGate extends StatelessWidget {
  const _CompanionRouteGate({required this.state, required this.onRetry});

  final EventSuccessCompanionRouteState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => switch (state.status) {
    EventSuccessCompanionRouteStatus.loading => CompanionSkeleton(
      event: state.event,
    ),
    EventSuccessCompanionRouteStatus.message => CompanionEmptyState(
      reason: state.message!.reason,
      title: state.message!.title,
      message: state.message!.message,
      onContinue: () =>
          continueFromCompanion(context, state.message!.reason, state.event),
      event: state.event,
    ),
    EventSuccessCompanionRouteStatus.error => CompanionErrorState(
      error: state.error!,
      errorContext: state.retryIntent == EventSuccessCompanionRetryIntent.uid
          ? AppErrorContext.auth
          : AppErrorContext.event,
      onRetry: onRetry,
      event: state.event,
    ),
    EventSuccessCompanionRouteStatus.ready => const SizedBox.shrink(),
  };
}
