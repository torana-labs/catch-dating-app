part of '../event_success_companion_screen.dart';

bool _companionCanPop(BuildContext context) =>
    Navigator.maybeOf(context)?.canPop() ?? false;

void _popCompanion(BuildContext context) {
  Navigator.maybeOf(context)?.maybePop();
}

/// The companion's frame on every state: a night tool screen whose top bar
/// names the event (or the companion while it loads) and goes back when
/// there is somewhere to go back to. The frame scrolls the body, except on
/// the [fixed] stage, whose motion fills the frame behind a [CatchPane].
/// [EventSuccessCompanionKeys.scrollView] marks the frame, so a test finds
/// the companion's page scroll in it whichever owns it.
class CompanionScaffold extends StatelessWidget {
  const CompanionScaffold({
    super.key,
    required this.body,
    this.title,
    this.place,
    this.dock,
    this.format,
    this.fixed = false,
  });

  final Widget body;

  /// The body fills the frame and scrolls itself in a [CatchPane].
  final bool fixed;

  /// The event's format colour, for the spotlight and meters.
  final CatchFormat? format;

  /// The event's title; null names the companion itself, for a body whose own
  /// heading is the event.
  final String? title;

  /// Where the event is, under its title.
  final String? place;
  final CatchDock? dock;

  @override
  Widget build(BuildContext context) {
    final canPop = _companionCanPop(context);
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title:
          title ??
          context
              .l10n
              .eventSuccessEventSuccessCompanionScreenTitleEventCompanion,
      status: place,
      back: canPop
          ? CatchTopBarBack(
              label: context
                  .l10n
                  .eventSuccessEventSuccessCompanionSharedMessageBack,
              onPressed: () => _popCompanion(context),
            )
          : null,
    );
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: format,
      child: fixed
          ? CatchScreen.fixed(
              key: EventSuccessCompanionKeys.scrollView,
              topBar: topBar,
              dock: dock,
              body: body,
            )
          : CatchScreen(
              key: EventSuccessCompanionKeys.scrollView,
              topBar: topBar,
              dock: dock,
              body: body,
            ),
    );
  }
}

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
    this.event,
  });

  final EventSuccessCompanionRouteReason reason;
  final String title;
  final String message;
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
                  l10n.companionFindEvents,
                EventSuccessCompanionRouteReason.signedOut =>
                  l10n.coreAppErrorMessageVisiblecopySignIn,
                EventSuccessCompanionRouteReason.noBooking ||
                EventSuccessCompanionRouteReason.notReady =>
                  l10n.companionSeeEvent,
              },
              onPressed: () => _goOn(context),
            ),
          ],
        ),
      ),
    );
  }

  void _goOn(BuildContext context) {
    final event = this.event;
    if (event == null) {
      context.goNamed(Routes.exploreScreen.name);
      return;
    }
    final pathParameters = {
      'organizerId': event.organizerId,
      'eventId': event.id,
    };
    if (reason == EventSuccessCompanionRouteReason.signedOut) {
      context.go(
        Uri(
          path: Routes.authScreen.path,
          queryParameters: {
            'from': context.namedLocation(
              Routes.eventSuccessCompanionScreen.name,
              pathParameters: pathParameters,
            ),
          },
        ).toString(),
      );
      return;
    }
    context.goNamed(
      Routes.eventDetailScreen.name,
      pathParameters: pathParameters,
    );
  }
}
