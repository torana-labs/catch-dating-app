import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_sheet.dart';
import 'package:catch_host_app/live/formats/formats_courts_screen.dart';
import 'package:catch_host_app/live/formats/formats_crawl_screen.dart';
import 'package:catch_host_app/live/formats/formats_mix_screen.dart';
import 'package:catch_host_app/live/formats/formats_pods_screen.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_needs_screen.dart';
import 'package:catch_host_app/live/live_night_alerts_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_room_map_controller.dart';
import 'package:catch_host_app/live/live_room_screen.dart';
import 'package:catch_host_app/live/live_scores_screen.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/live_step_controller.dart';
import 'package:catch_host_app/live/live_tools_screen.dart';
import 'package:catch_host_app/live/matches/matches_actions.dart';
import 'package:catch_host_app/live/matches/matches_body.dart';
import 'package:catch_host_app/live/matches/matches_controller.dart';
import 'package:catch_host_app/live/matches/matches_standings_body.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The live console for a night in one room: the step running now and what
/// is next, the room, what needs the host and tonight's plan, always on
/// the night theme. Now, Scores and Room switch in place on one screen (the
/// view is the link's `liveView`); the door and the format's own board open
/// from the header.
///
/// It keeps a one-second clock for the step's time left, watches
/// [hostLiveControllerProvider] and turns the body's callbacks into the
/// existing run-of-show, help, delivery and late-arrival commands, the door
/// and the compose screen. Every read behind it is a listener.
class HostLiveScreen extends ConsumerStatefulWidget {
  const HostLiveScreen({
    super.key,
    required this.organizer,
    required this.event,
    required this.onBack,
    required this.onOpenGuests,
    this.initialView = HostLiveView.now,
    this.now,
  });

  final Organizer organizer;
  final Event event;
  final VoidCallback onBack;

  /// The view to open on when the link names none.
  final HostLiveView initialView;

  /// Opens the door: the guest list for this event.
  final VoidCallback onOpenGuests;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostLiveScreen> createState() => _HostLiveScreenState();
}

class _HostLiveScreenState extends ConsumerState<HostLiveScreen> {
  DateTime? _clockNow;
  Timer? _tick;

  /// The match, turn or team the last change on the board is about.
  String? _target;

  /// The step the dock was last pressed for.
  String? _step;

  /// When the matches were last known to be fresh.
  DateTime? _boardAsOf;

  /// The view shown when the console is not on a router, as in previews.
  late HostLiveView _localView = widget.initialView;

  DateTime get _now => widget.now ?? _clockNow ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  @override
  void didUpdateWidget(HostLiveScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.now != widget.now) _scheduleTick();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _scheduleTick() {
    _tick?.cancel();
    if (widget.now != null) return;
    final clock = ref.read(appClockProvider);
    final current = clock.now();
    _clockNow = current;
    final nextSecond = DateTime(
      current.year,
      current.month,
      current.day,
      current.hour,
      current.minute,
      current.second + 1,
    );
    _tick = clock.timer(nextSecond.difference(current), () {
      if (!mounted) return;
      setState(_scheduleTick);
    });
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final state = ref.watch(hostLiveControllerProvider(event));
    final stepMutations = [
      EventSuccessController.updateStepMutation,
      HostLiveStepCommands.pauseMutation,
      // A board of matches says over its dock why it could not finish.
      if (!state.contests) EventSuccessController.completePlanMutation,
    ];
    keepNewestMutationFailure(ref, stepMutations);
    final steps = [for (final mutation in stepMutations) ref.watch(mutation)];
    final placeErrors = <String, Object>{
      for (final need in state.needs.whereType<HostLiveArrivalNeed>())
        need.id: ?failedMutationError(
          ref.watch(EventSuccessController.resolveLateArrivalMutation(need.id)),
        ),
    };
    final changes = [for (final (_, change) in hostMatchesChanges) change];
    keepNewestMutationFailure(ref, changes);
    final change = hostMatchesChangeOf([
      for (final change in changes) ref.watch(change),
    ], target: _target);
    final actions = HostLiveActions(
      context: context,
      ref: ref,
      organizer: widget.organizer,
      event: event,
      now: widget.now,
      onOpenGuests: widget.onOpenGuests,
    );
    // The room view shows once the night has a seat map, or its failure.
    final roomMap = ref.watch(hostLiveRoomMapProvider(event));
    final seats = roomMap.value != null || roomMap.hasError;
    // The format's own board, when the night shows one.
    final format = state.formatView;
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final expanded =
              CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
          final topBar = hostLiveTopBar(
            context,
            event: event,
            now: _now,
            back: widget.onBack,
            actions: [
              CatchIconAction.icon(
                key: const ValueKey<String>('host-live-guests'),
                icon: CatchIcons.people,
                tooltip: l10n.hostLiveViewGuests,
                onPressed: widget.onOpenGuests,
              ),
              if (format != null)
                CatchIconAction.icon(
                  key: const ValueKey<String>('host-live-format'),
                  icon: CatchIcons.grid,
                  tooltip: hostLiveFormatViewLabel(l10n, format),
                  onPressed: () => actions.openFormatBoard(format),
                ),
            ],
          );
          final alerts = ref.watch(
            hostLiveNightAlertsProvider(event, hostLiveAlertMinute(_now)),
          );
          void retry() => ref
              .read(hostLiveReadActionsProvider)
              .retry(
                event,
                error: state.needsError ?? alerts.error ?? state.error,
              );
          final matches = state.contests
              ? _matches(
                  context,
                  state,
                  actions,
                  alerts,
                  change,
                  placeErrors,
                  retry,
                )
              : null;
          final now =
              matches?.body ??
              HostLiveBody(
                state: state,
                now: _now,
                changingStep: steps.any((step) => step.isPending),
                stepError: steps.map(failedMutationError).nonNulls.firstOrNull,
                placeErrors: placeErrors,
                onNext: () => actions.setStep(state, state.activeIndex + 1),
                onBack: () => actions.setStep(state, state.activeIndex - 1),
                onPause: () => actions.pause(state, resume: false),
                onResume: () => actions.pause(state, resume: true),
                onFinish: () => actions.finish(state),
                onOpenNeed: (need) => actions.openNeed(state, need),
                onAllNeeds: actions.openNeeds,
                onTools: () => openHostLiveTools(context, event),
                onEnterScores: () => _select(HostLiveView.scores),
                onMessage: actions.messageEveryone,
                onRetry: retry,
                alerts: alerts,
              );
          final views = hostLiveViews(state, expanded: expanded, seats: seats);
          if (views.length < 2) {
            const key = ValueKey<String>('host-live-screen');
            // The tablet's two panes scroll on their own.
            return expanded
                ? CatchScreen.fixed(key: key, topBar: topBar, body: now)
                : CatchScreen(key: key, topBar: topBar, body: now);
          }
          return CatchViewScreen<HostLiveView>(
            key: const ValueKey<String>('host-live-screen'),
            topBar: topBar,
            label: l10n.hostLiveViewsLabel,
            selected: _view(context),
            onSelected: _select,
            views: [
              for (final view in views)
                // The tablet's two panes scroll on their own.
                if (view == HostLiveView.now && expanded)
                  CatchScreenView<HostLiveView>.fixed(
                    value: view,
                    label: hostLiveViewLabel(
                      l10n,
                      view,
                      outcome: state.outcome,
                      contests: state.contests,
                    ),
                    body: now,
                    dock: matches?.dock,
                  )
                else
                  CatchScreenView<HostLiveView>(
                    value: view,
                    label: hostLiveViewLabel(
                      l10n,
                      view,
                      outcome: state.outcome,
                      contests: state.contests,
                    ),
                    dock: view == HostLiveView.now ? matches?.dock : null,
                    body: switch (view) {
                      HostLiveView.now => now,
                      HostLiveView.scores when matches != null =>
                        HostMatchesStandingsBody(
                          state: matches.state,
                          onRetry: matches.onRetry,
                        ),
                      HostLiveView.scores => HostLiveScoresSection(
                        event: event,
                      ),
                      HostLiveView.room => HostLiveRoomSection(event: event),
                    },
                  ),
            ],
          );
        },
      ),
    );
  }

  /// The board of an event on matches or stage turns, with its dock. It
  /// takes the place of the run of show; help, late arrivals and messages
  /// stay in Needs you now.
  ({HostMatchesState state, Widget body, CatchDock? dock, VoidCallback onRetry})
  _matches(
    BuildContext context,
    HostLiveState state,
    HostLiveActions actions,
    HostLiveNightAlerts alerts,
    HostMatchesChange change,
    Map<String, Object> placeErrors,
    VoidCallback retryNeeds,
  ) {
    final event = widget.event;
    final matches = ref.watch(hostMatchesControllerProvider(event));
    final online = !ref.watch(isObviouslyOfflineProvider);
    if (online && matches.board != null) _boardAsOf = _now;
    final live = HostMatchesLiveActions(
      context: context,
      ref: ref,
      event: event,
      state: matches,
      now: _now,
      onTeams: () => actions.openFormatBoard(HostLiveFormatView.mix),
      onTarget: (target) => setState(() => _target = target),
      onStep: (step) => setState(() => _step = step),
    );
    final board = live.board;
    final step = state.status == HostLiveStatus.running
        ? live.nextStep(
            change: change,
            onFinish: () => unawaited(_finish(context, state, actions)),
          )
        : null;
    final failure = switch (change.failure) {
      final failure?
          // It goes when the board moves on to another step.
          when (failure.spot == HostMatchesSpot.step && step?.id == _step) ||
              (failure.spot == HostMatchesSpot.draw &&
                  !(matches.board?.shown ?? false)) =>
        failure.error,
      _ => null,
    };
    return (
      state: matches,
      onRetry: board.onRetry,
      dock: step == null
          ? null
          : CatchDock(
              header: failure == null && step.caption == null
                  ? null
                  : CatchStack(
                      children: [
                        if (failure != null)
                          CatchLocalizedErrorBanner(
                            failure,
                            context: AppErrorContext.event,
                          ),
                        if (step.caption case final caption?)
                          CatchText(
                            caption,
                            variant: CatchTextVariant.bodySmall,
                            tone: CatchTextTone.secondary,
                          ),
                      ],
                    ),
              primary: step.primary,
              secondary: step.secondary,
            ),
      body: HostMatchesBody(
        state: matches,
        now: _now,
        startsAt: event.startTime,
        endsAt: event.endTime,
        actions: board,
        change: change,
        online: online,
        asOf: _boardAsOf,
        needs: (rows) => HostLiveNeedsSection(
          state: state,
          now: _now,
          alerts: alerts,
          placeErrors: placeErrors,
          leading: rows,
          onOpenNeed: (need) => actions.openNeed(state, need),
          onAllNeeds: actions.openNeeds,
          onRetry: retryNeeds,
        ),
        footer: HostLiveNightSection(
          onMessage: actions.messageEveryone,
          onTools: () => openHostLiveTools(context, event),
        ),
      ),
    );
  }

  Future<void> _finish(
    BuildContext context,
    HostLiveState state,
    HostLiveActions actions,
  ) async {
    final l10n = context.l10n;
    final sure = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.hostMatchesFinishTitle,
      message: l10n.hostMatchesFinishBody,
      confirmLabel: l10n.hostMatchesFinishEvent,
    );
    if ((sure ?? false) && mounted) actions.finish(state);
  }

  HostLiveView _view(BuildContext context) =>
      routeViewOf(context, hostLiveRouteView) ?? _localView;

  void _select(HostLiveView view) {
    if (!switchRouteView(context, hostLiveRouteView, view)) {
      setState(() => _localView = view);
    }
  }
}

/// Where the live console keeps its view: `liveView`, since the console
/// opens on an event's link, whose `section` says the console is open and
/// whose list beside it owns `view`. Every switch writes it.
const hostLiveRouteView = RouteView<HostLiveView>(
  key: 'liveView',
  values: HostLiveView.values,
);

/// [now] to the minute, so the night alerts reread once a minute rather
/// than on every tick.
DateTime hostLiveAlertMinute(DateTime now) =>
    DateTime(now.year, now.month, now.day, now.hour, now.minute);

/// The live top bar: the event's title, back, and the live tag with the
/// time now.
CatchTopBar hostLiveTopBar(
  BuildContext context, {
  required Event event,
  required DateTime now,
  VoidCallback? back,
  List<Widget> actions = const <Widget>[],
}) => CatchTopBar(
  variant: CatchTopBarVariant.live,
  title: event.title,
  back: CatchTopBarBack(label: context.l10n.hostLiveBack, onPressed: back),
  live: context.l10n.hostLiveTag(time: AppTimeFormatters.time(now)),
  actions: actions,
);

/// What the console's rows and buttons do: the existing run-of-show
/// commands, the help and delivery reviews, placing a late arrival, the
/// door, the compose screen, the needs list and the format's own board.
class HostLiveActions {
  const HostLiveActions({
    required this.context,
    required this.ref,
    required this.organizer,
    required this.event,
    required this.onOpenGuests,
    this.now,
  });

  final BuildContext context;
  final WidgetRef ref;
  final Organizer organizer;
  final Event event;
  final VoidCallback onOpenGuests;

  /// The fixed clock handed on to the screens this one opens.
  final DateTime? now;

  void setStep(HostLiveState state, int index) {
    if (index < 0 || index >= state.steps.length) return;
    runHostLiveCommand(
      EventSuccessController.updateStepMutation.run(
        ref,
        (tx) => tx
            .get(eventSuccessControllerProvider.notifier)
            .updateActiveStep(
              eventId: event.id,
              activeStepIndex: index,
              expectedRevision: state.liveControlRevision,
              activeStepIsActivity: eventSuccessStepIsActivity(
                state.steps[index].step,
              ),
            ),
      ),
    );
  }

  /// Pauses the active step, or resumes it when [resume].
  void pause(HostLiveState state, {required bool resume}) => runHostLiveCommand(
    HostLiveStepCommands.pauseMutation.run(ref, (tx) {
      final commands = tx.get(hostLiveStepCommandsProvider.notifier);
      return resume
          ? commands.resume(
              eventId: event.id,
              expectedRevision: state.liveControlRevision,
            )
          : commands.pause(
              eventId: event.id,
              expectedRevision: state.liveControlRevision,
            );
    }),
  );

  void finish(HostLiveState state) => runHostLiveCommand(
    EventSuccessController.completePlanMutation.run(
      ref,
      (tx) => tx
          .get(eventSuccessControllerProvider.notifier)
          .completePlan(
            eventId: event.id,
            expectedRevision: state.liveControlRevision,
            accountabilityAcknowledged: false,
          ),
    ),
  );

  void openNeed(HostLiveState state, HostLiveNeed need) {
    switch (need) {
      case HostLiveHelpNeed(:final request):
        unawaited(
          showCatchBottomSheet<void>(
            context: context,
            builder: (_) => EventAssistanceHelpSheet(
              scope: request.scope,
              query: EventAssistanceCaseQuery(
                organizerId: event.organizerId,
                eventId: event.id,
              ),
            ),
          ),
        );
      case HostLiveDeliveryNeed(:final delivery):
        unawaited(
          showCatchBottomSheet<void>(
            context: context,
            builder: (_) => EventAssistanceDeliverySheet(
              scope: delivery.scope,
              query: EventAssistanceDeliveryQuery(
                organizerId: event.organizerId,
                eventId: event.id,
              ),
            ),
          ),
        );
      case HostLiveArrivalNeed(:final arrival):
        // One for each late arrival, so a failure stands over its row and goes
        // with it.
        runHostLiveCommand(
          EventSuccessController.resolveLateArrivalMutation(need.id).run(
            ref,
            (tx) => tx
                .get(eventSuccessControllerProvider.notifier)
                .resolveLateArrival(
                  eventId: event.id,
                  uid: arrival.uid,
                  expectedRevision: state.presenceRevision,
                ),
          ),
        );
    }
  }

  /// Opens the format's own board (courts, team mixing, the crawl's stops
  /// or pods) over the console.
  void openFormatBoard(HostLiveFormatView format) {
    switch (format) {
      case HostLiveFormatView.courts:
        _push(
          // page-route: in-place -- takes the live event and its callbacks;
          // it gets a named route once it loads the event by id.
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: hostLiveSubscreenRouteName),
            builder: (_) => HostFormatsCourtsScreen(event: event, now: now),
          ),
        );
      case HostLiveFormatView.mix:
        _push(
          // page-route: in-place -- takes the live event and its callbacks;
          // it gets a named route once it loads the event by id.
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: hostLiveSubscreenRouteName),
            builder: (_) => HostFormatsMixScreen(event: event, now: now),
          ),
        );
      case HostLiveFormatView.crawl:
        _push(
          // page-route: in-place -- takes the live event and its callbacks;
          // it gets a named route once it loads the event by id.
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: hostLiveSubscreenRouteName),
            builder: (_) => HostFormatsCrawlScreen(
              organizer: organizer,
              event: event,
              now: now,
            ),
          ),
        );
      case HostLiveFormatView.pods:
        _push(
          // page-route: in-place -- takes the live event and its callbacks;
          // it gets a named route once it loads the event by id.
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: hostLiveSubscreenRouteName),
            builder: (_) => HostFormatsPodsScreen(event: event),
          ),
        );
    }
  }

  void openNeeds() => _push(
    // page-route: in-place -- takes the live event and its callbacks;
    // it gets a named route once it loads the event by id.
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: hostLiveSubscreenRouteName),
      builder: (_) => HostLiveNeedsScreen(
        organizer: organizer,
        event: event,
        onOpenGuests: onOpenGuests,
        now: now,
      ),
    ),
  );

  void messageEveryone() => context.pushNamed(
    Routes.hostInboxScreen.name,
    queryParameters: {'eventId': event.id},
    extra: organizer,
  );

  /// Each page names its screen in its own route, so the route inventory
  /// can read every one.
  void _push(MaterialPageRoute<void> route) =>
      unawaited(Navigator.of(context).push(route));
}

/// Runs a console command and lets it fail quietly here: its mutation is
/// watched for errors, which the page shows where it was asked for.
void runHostLiveCommand(Future<Object?> command) =>
    unawaited(command.then<void>((_) {}, onError: (Object _) {}));

/// The name the console's Needs and format board pages are pushed under.
const hostLiveSubscreenRouteName = 'host-live-view';
