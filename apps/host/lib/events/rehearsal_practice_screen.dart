import 'dart:async';

import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_host_app/events/rehearsal_practice_actions.dart';
import 'package:catch_host_app/events/rehearsal_practice_controller.dart';
import 'package:catch_host_app/events/rehearsal_practice_scores_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_state.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/live/formats/formats_crawl_body.dart';
import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_host_app/live/formats/formats_run_body.dart';
import 'package:catch_host_app/live/formats/widgets/formats_crawl_move_sheet.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/live_step_dock.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_controller.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_simulator_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A rehearsal, practised on the rebuilt console: the one-room live
/// console, the run console or the crawl board, whichever the rehearsed
/// night runs on, on the night theme and the rehearsal's virtual clock.
///
/// It watches [hostRehearsalPracticeControllerProvider], which builds the
/// consoles' own states from the rehearsal's made-up guests. Every button
/// runs a rehearsal command ([HostRehearsalPracticeActions]): steps,
/// pause and finish move the rehearsal's run, placing a late arrival makes
/// that guest arrive, and Tools opens practice tools. Buttons that would
/// message real guests say that practice sends nothing.
class HostRehearsalPracticeScreen extends ConsumerStatefulWidget {
  const HostRehearsalPracticeScreen({
    super.key,
    required this.organizerId,
    required this.sessionId,
  });

  final String organizerId;
  final String sessionId;

  @override
  ConsumerState<HostRehearsalPracticeScreen> createState() =>
      _HostRehearsalPracticeScreenState();
}

class _HostRehearsalPracticeScreenState
    extends ConsumerState<HostRehearsalPracticeScreen> {
  /// The step command pressed last here; none while Tools runs its own.
  HostLiveStepPress? _step;

  /// The late guest last placed, whose row says it when that fails.
  String? _arriving;

  /// The crawl's move sheet is up.
  bool _moving = false;

  /// The live console's view: Now, or Scores when the practice keeps score.
  HostLiveView _view = HostLiveView.now;
  HostFormatsLeave _leave = HostFormatsLeave.inTen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(
      hostRehearsalPracticeControllerProvider(widget.sessionId),
    );
    final busy = ref.watch(hostRehearsalPracticeBusyProvider(widget.sessionId));
    final failures = [
      EventRehearsalController.controlMutation,
      EventRehearsalController.behaviorMutation,
    ];
    keepNewestMutationFailure(ref, failures);
    final controlled = ref.watch(failures.first);
    final behaved = ref.watch(failures.last);
    // Tools runs the same commands and says by itself what failed there.
    final stepError = _step == null ? null : failedMutationError(controlled);
    final guestError = _arriving == null ? null : failedMutationError(behaved);
    final actions = HostRehearsalPracticeActions(
      context: context,
      ref: ref,
      organizerId: widget.organizerId,
      sessionId: widget.sessionId,
    );
    // The practice's own clock; there is none until the practice is read.
    final now = state.now;
    // While it loads each console draws its sample, whose step starts then.
    final consoleNow = now ?? HostLiveState.sample.steps.first.startsAt;
    final session = state.rehearsal?.session;
    void tools() {
      setState(() {
        _step = null;
        _arriving = null;
      });
      openHostRehearsalPracticeTools(
        context,
        organizerId: widget.organizerId,
        sessionId: widget.sessionId,
      );
    }

    final crawl = state.crawl;
    final next = now != null && crawl.status == HostFormatsCrawlStatus.running
        ? crawl.nextStop(now)
        : null;
    final current = now == null || next == null ? -1 : crawl.currentIndex(now);
    void control(
      EventRehearsalControlAction action, [
      HostLiveStepPress press = HostLiveStepPress.main,
    ]) {
      if (session == null) return;
      setState(() => _step = press);
      actions.control(session, action);
    }

    void arrive(String need, String actorId) {
      if (session == null) return;
      setState(() => _arriving = need);
      actions.behave(session, actorId, EventRehearsalBehavior.arrive);
    }

    final Widget body = switch (state.status) {
      HostRehearsalPracticeStatus.missing => CatchDataBody<void>(
        data: CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.noResults,
            title: l10n.hostEventsRehearsalGone,
            message: l10n.hostEventsMissingBody,
          ),
        ),
        sample: null,
        sectionsBuilder: (_) => const [],
      ),
      HostRehearsalPracticeStatus.error => CatchDataBody<void>(
        data: CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsRehearsalErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: _retry,
          ),
        ),
        sample: null,
        sectionsBuilder: (_) => const [],
      ),
      // Each console draws its own loading.
      HostRehearsalPracticeStatus.loading ||
      HostRehearsalPracticeStatus.ready => switch (state.console) {
        HostRehearsalPracticeConsole.live => HostLiveBody(
          state: state.live,
          now: consoleNow,
          placeErrors: {?_arriving: ?guestError},
          onOpenNeed: (need) => switch (need) {
            HostLiveArrivalNeed(:final arrival) => arrive(need.id, arrival.uid),
            // Practice raises help and messages through practice tools.
            HostLiveHelpNeed() || HostLiveDeliveryNeed() => tools(),
          },
          onAllNeeds: tools,
          onEnterScores: () => setState(() => _view = HostLiveView.scores),
          onMessage: actions.nothingSent,
          onRetry: _retry,
          onTools: tools,
        ),
        HostRehearsalPracticeConsole.run => HostFormatsRunBody(
          state: state.run,
          now: consoleNow,
          onAccounted: (_) => tools(),
          // Made-up runners have no phone number.
          onCall: (_) {},
          onGuests: () => _openGuests(state),
          onTools: tools,
          onClose: () => control(EventRehearsalControlAction.complete),
          onRetry: _retry,
        ),
        HostRehearsalPracticeConsole.crawl => HostFormatsCrawlBody(
          state: state.crawl,
          now: consoleNow,
          onMove: () => setState(() => _moving = true),
          onMessage: actions.nothingSent,
          onSweep: () => control(EventRehearsalControlAction.complete),
          onGuests: () => _openGuests(state),
          onTools: tools,
          onRetry: _retry,
        ),
      },
    };
    final failure = stepError ?? guestError;
    final CatchDock? dock;
    if (state.console == HostRehearsalPracticeConsole.live) {
      dock = session != null && HostLiveStepDock.shownFor(state.live)
          ? HostLiveStepDock(
              l10n,
              state: state.live,
              working: busy ? _step : null,
              error: stepError,
              onNext: () {
                setState(() => _step = HostLiveStepPress.main);
                actions.next(session);
              },
              onBack: () => control(
                EventRehearsalControlAction.previous,
                HostLiveStepPress.back,
              ),
              onPause: session.status == EventRehearsalStatus.running
                  ? () => control(
                      EventRehearsalControlAction.pause,
                      HostLiveStepPress.pause,
                    )
                  : null,
              onResume: session.status == EventRehearsalStatus.paused
                  ? () => control(EventRehearsalControlAction.resume)
                  : null,
              onFinish: () => control(EventRehearsalControlAction.complete),
            )
          : null;
    } else {
      // The run and the crawl have nowhere to say it, and their button is the
      // last thing on the page.
      dock = failure == null
          ? null
          : CatchDock.custom(
              child: CatchLocalizedErrorBanner(
                failure,
                context: AppErrorContext.event,
              ),
            );
    }
    return PopScope(
      canPop: !_moving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _moving = false);
      },
      child: CatchRoot(
        theme: CatchThemeMode.night,
        format: switch (state.console) {
          HostRehearsalPracticeConsole.live => state.live.format,
          HostRehearsalPracticeConsole.run => CatchFormat.run,
          HostRehearsalPracticeConsole.crawl => CatchFormat.nightsOut,
        },
        child: Builder(
          builder: (context) {
            final expanded =
                CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
            final live = state.console == HostRehearsalPracticeConsole.live;
            final topBar = CatchTopBar(
              variant: CatchTopBarVariant.live,
              title: state.event?.title ?? l10n.hostEventsRehearsalScreenTitle,
              back: CatchTopBarBack(
                label: l10n.hostLiveBack,
                onPressed: () => unawaited(_leaveRehearsal(session)),
              ),
              // Rehearsal names the practice; the tag is its virtual clock.
              // The title says it until the event's name is read.
              status: state.event == null
                  ? null
                  : l10n.hostEventsRehearsalScreenTitle,
              live: now == null ? null : AppTimeFormatters.time(now),
              actions: [
                if (state.rehearsal != null)
                  CatchIconAction.toolbar(
                    key: const ValueKey<String>('host-rehearsal-guests'),
                    icon: CatchIcons.people,
                    tooltip: l10n.hostLiveViewGuests,
                    onPressed: () => _openGuests(state),
                  ),
              ],
            );
            final overlay = _moving && next != null
                ? HostFormatsCrawlMoveSheet(
                    from: current < 0 ? null : crawl.stops[current],
                    to: next,
                    host: crawl.host,
                    leave: _leave,
                    onLeave: (leave) => setState(() => _leave = leave),
                    onSend: (_) {
                      setState(() => _moving = false);
                      actions.nothingSent();
                    },
                    stopNumber: crawl.stops.indexOf(next) + 1,
                  )
                : null;
            // Practice has no room or format board: they read and move a
            // real event's guests.
            final views = live && session != null
                ? hostLiveViews(
                    state.live,
                    expanded: expanded,
                    seats: false,
                  ).where((view) => view != HostLiveView.room).toList()
                : const [HostLiveView.now];
            if (views.length < 2) {
              const key = ValueKey<String>('host-rehearsal-practice-screen');
              // The tablet's two live panes scroll on their own.
              return live && expanded
                  ? CatchScreen.fixed(
                      key: key,
                      topBar: topBar,
                      body: body,
                      overlay: overlay,
                      dock: dock,
                    )
                  : CatchScreen(
                      key: key,
                      topBar: topBar,
                      body: body,
                      overlay: overlay,
                      dock: dock,
                    );
            }
            // view-switch: local -- a rehearsal is a throwaway practice
            // run, so which view it shows is not worth keeping in its link.
            return CatchViewScreen<HostLiveView>(
              key: const ValueKey<String>('host-rehearsal-practice-screen'),
              topBar: topBar,
              label: l10n.hostLiveViewsLabel,
              selected: _view,
              onSelected: (view) => setState(() => _view = view),
              overlay: overlay,
              views: [
                for (final view in views)
                  // The tablet's two panes scroll on their own.
                  if (view == HostLiveView.now && expanded)
                    CatchScreenView<HostLiveView>.fixed(
                      value: view,
                      dock: dock,
                      label: hostLiveViewLabel(
                        l10n,
                        view,
                        outcome: state.live.outcome,
                      ),
                      body: body,
                    )
                  else
                    CatchScreenView<HostLiveView>(
                      value: view,
                      dock: view == HostLiveView.now ? dock : null,
                      label: hostLiveViewLabel(
                        l10n,
                        view,
                        outcome: state.live.outcome,
                      ),
                      body: view == HostLiveView.now
                          ? body
                          : HostRehearsalPracticeScoresSection(
                              organizerId: widget.organizerId,
                              sessionId: widget.sessionId,
                            ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// The made-up guest list, in a sheet over the practice.
  void _openGuests(HostRehearsalPracticeState state) {
    final rehearsal = state.rehearsal;
    if (rehearsal == null) return;
    unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => CatchSheet.sections([
          EventRehearsalRosterSection(rehearsal: rehearsal),
        ], title: context.l10n.hostLiveViewGuests),
      ),
    );
  }

  void _retry() => ref.invalidate(eventRehearsalProvider(widget.sessionId));

  Future<void> _leaveRehearsal(EventRehearsalSession? session) async {
    if (session?.hasStarted == true) {
      final l10n = context.l10n;
      final confirmed = await showCatchConfirmDialog(
        context: context,
        title: l10n.hostEventRehearsalLeaveTitle,
        message: l10n.hostEventRehearsalLeaveBody,
        confirmLabel: l10n.hostEventRehearsalLeaveAction,
      );
      if (confirmed != true || !mounted) return;
    }
    if (mounted) hostWorkspaceBack(context);
  }
}
