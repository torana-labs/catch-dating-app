import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/parts/live_need_row.dart';
import 'package:catch_live/parts/live_plan_step_row.dart';
import 'package:catch_live/parts/live_score_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The live console's views, switched in place on one screen: the night
/// now, the scoreboard when the night keeps score, and the room on a tablet
/// or when the night has a saved seat layout. The door (the guest list) and
/// the format's own board are other screens, opened from the header.
enum HostLiveView { now, scores, room }

/// The live console's views for a night: Now always, Scores when the night
/// keeps score, and Room on an expanded window or when the night seats
/// guests by a saved layout. One view means no switcher.
List<HostLiveView> hostLiveViews(
  HostLiveState state, {
  required bool expanded,
  required bool seats,
}) {
  final running =
      state.status == HostLiveStatus.running ||
      state.status == HostLiveStatus.finished;
  return [
    HostLiveView.now,
    if (running && state.scores) HostLiveView.scores,
    if (running && (seats || (state.room && expanded))) HostLiveView.room,
  ];
}

/// A view's name in the switcher.
String hostLiveViewLabel(
  AppLocalizations l10n,
  HostLiveView view, {
  required EventSuccessUnitOutcome outcome,
  bool contests = false,
}) => switch (view) {
  HostLiveView.now => l10n.hostLiveViewNow,
  HostLiveView.scores when contests => l10n.hostMatchesStandings,
  HostLiveView.scores =>
    outcome == EventSuccessUnitOutcome.score
        ? l10n.hostLiveViewScores
        : l10n.hostLiveViewResults,
  HostLiveView.room => l10n.hostLiveViewRoom,
};

/// The format's own board's name: Courts, Teams, Stops or Pods.
String hostLiveFormatViewLabel(
  AppLocalizations l10n,
  HostLiveFormatView format,
) => switch (format) {
  HostLiveFormatView.courts => l10n.hostFormatsViewCourts,
  HostLiveFormatView.mix => l10n.hostFormatsViewTeams,
  HostLiveFormatView.crawl => l10n.hostFormatsViewStops,
  HostLiveFormatView.pods => l10n.hostFormatsViewPods,
};

/// The live console's Now view in board order. On a phone one column: the
/// step spotlight, its actions, the room and team stats, Needs you now,
/// tonight's plan and Message everyone. On an expanded window the
/// operations layout: the stage (spotlight, actions and the scores in two
/// columns) beside the side pane (stats, needs and the plan).
class HostLiveBody extends StatelessWidget {
  const HostLiveBody({
    super.key,
    required this.state,
    required this.now,
    required this.onNext,
    required this.onBack,
    required this.onFinish,
    required this.onOpenNeed,
    required this.onAllNeeds,
    required this.onEnterScores,
    required this.onMessage,
    required this.onChooseFormat,
    required this.onRetry,
    this.onPause,
    this.onResume,
    this.changingStep = false,
    this.alerts = const HostLiveNightAlerts(),
    this.onTools,
  });

  final HostLiveState state;

  /// The clock the step's time left and the plan read from.
  final DateTime now;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onFinish;
  final ValueChanged<HostLiveNeed> onOpenNeed;
  final VoidCallback onAllNeeds;
  final VoidCallback onEnterScores;
  final VoidCallback onMessage;

  /// Opens the event to pick what the night runs on, when it has no plan.
  final VoidCallback onChooseFormat;
  final VoidCallback onRetry;

  /// Stops the active step's clock; null hides Pause.
  final VoidCallback? onPause;

  /// Restarts a paused step's clock; null hides Resume.
  final VoidCallback? onResume;

  /// A step command is on its way.
  final bool changingStep;

  /// Opens night tools: settings, departures, pace groups and the full
  /// help and delivery queues; null hides it.
  final VoidCallback? onTools;

  /// Guests left out and open intro requests; each kind shows as one row
  /// in Needs you now that opens the full list.
  final HostLiveNightAlerts alerts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final expanded =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
    switch (state.status) {
      case HostLiveStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.detail),
        );
      case HostLiveStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? StateError('The night could not be read.'),
            title: l10n.loadFailedTonight,
            context: AppErrorContext.event,
            onRetry: onRetry,
          ),
        );
      case HostLiveStatus.noPlan:
        return CatchPageBody.screen(
          child: CatchEmptyState.because(
            CatchEmptyReason.needsFirst(
              title: l10n.hostLiveNoPlanTitle,
              message: l10n.emptyLiveNoPlanBody,
              action: CatchEmptyAction(
                label: l10n.emptyEventPlanForTheNightAction,
                onPressed: onChooseFormat,
              ),
            ),
            icon: CatchIcons.rules,
          ),
        );
      case HostLiveStatus.running || HostLiveStatus.finished:
        break;
    }

    final spotlight = _HostLiveSpotlight(
      state: state,
      now: now,
      expanded: expanded,
    );
    final actions =
        state.status == HostLiveStatus.finished || state.steps.isEmpty
        ? null
        : _HostLiveStepActions(
            state: state,
            changingStep: changingStep,
            onNext: onNext,
            onBack: onBack,
            onFinish: onFinish,
            onPause: onPause,
            onResume: onResume,
          );
    final stats = _HostLiveStats(state: state);
    final needs = HostLiveNeedsSection(
      state: state,
      now: now,
      alerts: alerts,
      onOpenNeed: onOpenNeed,
      onAllNeeds: onAllNeeds,
      onRetry: onRetry,
    );
    final plan = switch (CatchFilled.of(state.steps)) {
      final steps? => CatchSection(
        title: l10n.hostLivePlanTitle,
        timeline: true,
        dividers: expanded
            ? CatchSectionPlacement.none
            : CatchSectionPlacement.between,
        children: [
          for (final (index, step) in steps.indexed)
            LivePlanStepRow(
              key: ValueKey<String>('host-live-step-$index'),
              step: step.step,
              startsAt: step.startsAt,
              status: step.status,
              format: state.format,
            ),
        ],
      ),
      null => null,
    };
    final message = HostLiveNightSection(
      onMessage: onMessage,
      onTools: onTools,
    );

    if (expanded) {
      final scoresTitle = switch ((
        state.outcome == EventSuccessUnitOutcome.score,
        state.scoredRounds,
      )) {
        (true, 0) => l10n.hostLiveScoresTitle,
        (true, final round) => l10n.hostLiveScoresAfter(round: round),
        (false, 0) => l10n.hostLiveViewResults,
        (false, final round) => l10n.hostLiveResultsAfter(round: round),
      };
      final scores = !state.scores
          ? null
          : state.standings.isEmpty && state.scoresError != null
          ? CatchSection.failed(
              key: const ValueKey<String>('host-live-scores-error'),
              title: scoresTitle,
              message: l10n.loadFailedScores,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
          : state.standings.isEmpty && state.scoresChecking
          ? CatchSection.loading(title: scoresTitle)
          : CatchSection(
              title: scoresTitle,
              action: CatchSectionAction(
                label: l10n.hostLiveScoresEnter(round: state.scoredRounds + 1),
                onPressed: onEnterScores,
              ),
              columns: 2,
              whenEmpty: CatchEmptyReason.fillsItself(
                title: l10n.emptyLiveScoresTitle,
              ),
              children: [
                for (final entry in state.standings)
                  LiveScoreRow(
                    key: ValueKey<String>('host-live-score-${entry.unitId}'),
                    entry: entry,
                    total: state.outcome != EventSuccessUnitOutcome.rank,
                  ),
              ],
            );
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.operations,
          children: [
            CatchPane(
              child: CatchStack(
                gap: CatchStackGap.g20,
                children: [spotlight, ?actions, ?scores, message],
              ),
            ),
            CatchPane(
              child: CatchStack(
                gap: CatchStackGap.g20,
                children: [stats, needs, ?plan],
              ),
            ),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [spotlight, ?actions, stats, needs, ?plan, message],
      ),
    );
  }
}

/// Needs you now: what the format itself needs first, then guests asking for
/// help, waiting for a place or missing a message, and the night's alerts.
class HostLiveNeedsSection extends StatelessWidget {
  const HostLiveNeedsSection({
    super.key,
    required this.state,
    required this.now,
    required this.onOpenNeed,
    required this.onAllNeeds,
    required this.onRetry,
    this.alerts = const HostLiveNightAlerts(),
    this.leading = const [],
  });

  final HostLiveState state;
  final DateTime now;
  final ValueChanged<HostLiveNeed> onOpenNeed;
  final VoidCallback onAllNeeds;
  final VoidCallback onRetry;
  final HostLiveNightAlerts alerts;

  /// Rows the format adds: a match score to check.
  final List<Widget> leading;

  /// It shows this many requests; All N opens the rest.
  static const int needsShown = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final density =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded
        ? CatchIndexRowSize.compact
        : CatchIndexRowSize.roomy;
    final checking = state.needsChecking || alerts.checking;
    final error = state.needsError ?? alerts.error;
    // What is known shows at once. With nothing known yet the section says
    // which it is, still checking or could not be read, never all clear.
    if (state.needs.isEmpty && alerts.isEmpty && leading.isEmpty) {
      if (error != null) {
        return CatchSection.failed(
          key: const ValueKey<String>('host-live-needs-error'),
          title: l10n.hostLiveNeedsTitle,
          message: l10n.loadFailedWhatNeedsYou,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: onRetry,
        );
      }
      if (checking) return CatchSection.loading(title: l10n.hostLiveNeedsTitle);
    }
    return CatchSection(
      title: l10n.hostLiveNeedsTitle,
      note: checking ? l10n.hostLiveNeedsChecking : null,
      action: state.needs.length > needsShown || !alerts.isEmpty
          ? CatchSectionAction.opens(
              label: l10n.hostLiveNeedsAll(
                count:
                    state.needs.length +
                    alerts.leftOut.length +
                    alerts.intros.length,
              ),
              onPressed: onAllNeeds,
            )
          : null,
      whenEmpty: CatchEmptyReason.allClear(
        title: l10n.emptyLiveNeedsYouNowTitle,
      ),
      children: [
        ...leading,
        if (error != null)
          CatchIndexRow(
            key: const ValueKey<String>('host-live-needs-error'),
            title: l10n.loadFailedWhatNeedsYou,
            titleMaxLines: 3,
            density: density,
            onTap: null,
            end: CatchRowEnd.action(
              label: l10n.sharedActionTryAgain,
              onPressed: onRetry,
            ),
          ),
        if (alerts.leftOut.isNotEmpty)
          CatchIndexRow(
            key: const ValueKey<String>('host-live-left-out'),
            title: l10n.eventSuccessControlRoomExclusionAlertTitle,
            subtitle: l10n.eventSuccessControlRoomExclusionAlertBody(
              count: alerts.leftOut.length,
              minutes: alerts.leftOutMinutes,
            ),
            marker: CatchIndexRowTone.warning,
            end: const CatchRowEnd.opens(),
            density: density,
            onTap: onAllNeeds,
          ),
        if (alerts.intros.isNotEmpty)
          CatchIndexRow(
            key: const ValueKey<String>('host-live-intros'),
            title: l10n.eventSuccessEventSuccessHostSharedTextHelpMeSayHi,
            end: CatchRowEnd.value('${alerts.intros.length}'),
            density: density,
            onTap: onAllNeeds,
          ),
        for (final need in state.needs.take(needsShown))
          HostLiveNeedRow(
            key: ValueKey<String>('host-live-need-${need.id}'),
            need: need,
            now: now,
            density: density,
            onAction: () => onOpenNeed(need),
          ),
      ],
    );
  }
}

/// Message everyone and Night tools, at the end of the live view.
class HostLiveNightSection extends StatelessWidget {
  const HostLiveNightSection({
    super.key,
    required this.onMessage,
    required this.onTools,
  });

  final VoidCallback onMessage;

  /// Null hides Night tools.
  final VoidCallback? onTools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchButton(
          label: l10n.hostLiveMessageEveryone,
          leading: CatchIcon(CatchIcons.chat, size: CatchIconSize.md),
          variant: CatchButtonVariant.secondary,
          fullWidth: true,
          onPressed: onMessage,
        ),
        if (onTools != null)
          CatchButton(
            key: const ValueKey<String>('host-live-tools'),
            label: l10n.hostLiveTools,
            leading: CatchIcon(CatchIcons.settings, size: CatchIconSize.md),
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onTools,
          ),
      ],
    );
  }
}

/// One need as its row: a help request, a late arrival or a message.
class HostLiveNeedRow extends StatelessWidget {
  const HostLiveNeedRow({
    super.key,
    required this.need,
    required this.now,
    required this.onAction,
    this.density = CatchIndexRowSize.roomy,
  });

  final HostLiveNeed need;
  final DateTime now;
  final VoidCallback? onAction;
  final CatchIndexRowSize density;

  @override
  Widget build(BuildContext context) => switch (need) {
    HostLiveHelpNeed(:final request) => LiveCaseRow(
      request: request,
      now: now,
      density: density,
      onAction: onAction ?? () {},
    ),
    HostLiveArrivalNeed(:final arrival) => LiveArrivalRow(
      arrival: arrival,
      density: density,
      onAction: onAction,
    ),
    HostLiveDeliveryNeed(:final delivery) => LiveDeliveryRow(
      delivery: delivery,
      density: density,
      onAction: onAction ?? () {},
    ),
  };
}

/// The step running now in the format colour: where it sits in the plan,
/// the time left, its title and note, the time-in-step meter and what
/// guests see on their phones.
class _HostLiveSpotlight extends StatelessWidget {
  const _HostLiveSpotlight({
    required this.state,
    required this.now,
    required this.expanded,
  });

  final HostLiveState state;
  final DateTime now;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final step = state.activeStep;
    final total = state.steps.length;
    final finished = state.status == HostLiveStatus.finished;
    final beforeStart =
        step != null && state.activeIndex == 0 && now.isBefore(step.startsAt);
    final String kicker;
    final String? clock;
    final double progress;
    if (step == null || finished) {
      kicker = l10n.hostLiveFinishedKicker(total: total);
      clock = null;
      progress = 1;
    } else if (beforeStart) {
      kicker = l10n.hostLiveStepKickerFirst(total: total);
      clock = l10n.hostLiveStepStarts(
        time: AppTimeFormatters.time(step.startsAt),
      );
      progress = 0;
    } else {
      kicker = state.paused
          ? l10n.hostLivePausedKicker(
              index: state.activeIndex + 1,
              total: total,
            )
          : l10n.hostLiveStepKicker(index: state.activeIndex + 1, total: total);
      // A paused step's clock stands still where it stopped.
      final at = state.pausedAt ?? now;
      final endsAt = state.activeStepEndsAt ?? step.endsAt;
      final startedAt = state.stepStartedAt ?? step.startsAt;
      final left = endsAt.difference(at);
      clock = left.isNegative
          ? l10n.hostLiveStepOver(time: _clock(-left))
          : l10n.hostLiveStepLeft(time: _clock(left));
      final length = endsAt.difference(startedAt).inSeconds;
      progress = length <= 0
          ? 1
          : (at.difference(startedAt).inSeconds / length).clamp(0, 1);
    }
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: _spotlightColor(state.format),
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            gap: CatchStackGap.g8,
            children: [
              Flexible(
                child: CatchText(
                  kicker,
                  variant: CatchTextVariant.labelKicker,
                  maxLines: 1,
                ),
              ),
              if (clock != null)
                CatchText(
                  clock,
                  variant: CatchTextVariant.labelKicker,
                  numeric: true,
                ),
            ],
          ),
          CatchText(
            finished || step == null
                ? l10n.hostLiveFinishedTitle
                : step.step.title,
            variant: expanded
                ? CatchTextVariant.displayHero
                : CatchTextVariant.displayLg,
          ),
          CatchText(
            finished || step == null
                ? l10n.hostLiveFinishedNote
                : step.step.hostInstruction,
            variant: expanded
                ? CatchTextVariant.bodyLead
                : CatchTextVariant.body,
          ),
          CatchMeter(
            value: progress * 100,
            label: l10n.hostLiveStepMeter,
            size: expanded ? CatchMeterSize.lg : CatchMeterSize.md,
          ),
          if (!finished && step != null && !expanded)
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              align: CatchStackAlign.center,
              children: [
                CatchIcon(CatchIcons.mobile, size: CatchIconSize.xs),
                Flexible(
                  child: CatchText(
                    step.step.attendeeExperience,
                    variant: CatchTextVariant.labelKicker,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  static String _clock(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  static CatchSurfaceColor _spotlightColor(CatchFormat format) =>
      switch (format) {
        CatchFormat.run => CatchSurfaceColor.run,
        CatchFormat.dinner => CatchSurfaceColor.dinner,
        CatchFormat.games => CatchSurfaceColor.games,
        CatchFormat.courts => CatchSurfaceColor.courts,
        CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
      };
}

/// Pause and Next, or Finish the night on the last step. While paused:
/// Back a step and Resume. Without a pause command, Back a step and Next.
class _HostLiveStepActions extends StatelessWidget {
  const _HostLiveStepActions({
    required this.state,
    required this.changingStep,
    required this.onNext,
    required this.onBack,
    required this.onFinish,
    this.onPause,
    this.onResume,
  });

  final HostLiveState state;
  final bool changingStep;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onFinish;
  final VoidCallback? onPause;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final next = state.nextStep;
    final status = changingStep
        ? CatchButtonStatus.loading
        : CatchButtonStatus.idle;
    final onResume = this.onResume;
    if (state.paused && onResume != null) {
      return CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        children: [
          if (state.activeIndex > 0)
            CatchButton(
              label: l10n.hostLiveBackStep,
              variant: CatchButtonVariant.secondary,
              onPressed: changingStep ? null : onBack,
            ),
          Expanded(
            child: CatchButton(
              key: const ValueKey<String>('host-live-resume'),
              label: l10n.hostLiveResume,
              leading: CatchIcon(CatchIcons.play),
              fullWidth: true,
              status: status,
              onPressed: changingStep ? null : onResume,
            ),
          ),
        ],
      );
    }
    final onPause = this.onPause;
    final canPause = onPause != null && state.stepStartedAt != null;
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      children: [
        if (canPause)
          CatchButton(
            key: const ValueKey<String>('host-live-pause'),
            label: l10n.hostLivePause,
            leading: CatchIcon(CatchIcons.pause),
            variant: CatchButtonVariant.secondary,
            onPressed: changingStep ? null : onPause,
          )
        else if (state.activeIndex > 0)
          CatchButton(
            label: l10n.hostLiveBackStep,
            variant: CatchButtonVariant.secondary,
            onPressed: changingStep ? null : onBack,
          ),
        Expanded(
          child: CatchButton(
            label: next == null
                ? l10n.hostLiveFinish
                : l10n.hostLiveNext(step: next.step.title),
            fullWidth: true,
            status: status,
            onPressed: changingStep
                ? null
                : next == null
                ? onFinish
                : onNext,
          ),
        ),
      ],
    );
  }
}

/// In the room against the places, and the teams with the leader once a
/// round is scored (or who is still to come when the night has no teams).
class _HostLiveStats extends StatelessWidget {
  const _HostLiveStats({required this.state});

  final HostLiveState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final format = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final waiting = state.booked - state.checkedIn;
    return CatchStack(
      direction: CatchStackDirection.row,
      equal: true,
      children: [
        CatchMetricTile.stat(
          label: l10n.hostLiveStatInRoom,
          value: format.format(state.checkedIn),
          note: state.places > 0
              ? l10n.hostLiveStatPlaces(count: state.places)
              : null,
          noteTone: CatchMetricTileTone.success,
        ),
        if (state.teams > 0)
          CatchMetricTile.stat(
            label: l10n.hostLiveStatTeams,
            value: format.format(state.teams),
            note: switch (state.leader) {
              final leader? => l10n.hostLiveStatLeads(name: leader),
              null => null,
            },
          )
        else
          CatchMetricTile.stat(
            label: l10n.hostLiveStatNotHere,
            value: format.format(waiting < 0 ? 0 : waiting),
            note: l10n.hostLiveStatBooked(count: state.booked),
          ),
      ],
    );
  }
}
