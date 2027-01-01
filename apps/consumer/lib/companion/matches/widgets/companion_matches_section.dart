import 'package:catch_consumer_app/companion/matches/companion_matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_pages/live_room/widgets/event_contest_places_section.dart';
import 'package:catch_pages/live_room/widgets/event_contest_pool_section.dart';
import 'package:catch_pages/live_room/widgets/event_contest_score_section.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A guest's matches or stage turn: what they do next, any score waiting for
/// them, who they play with, and how everyone stands.
class CompanionMatchesSection extends StatelessWidget {
  const CompanionMatchesSection({
    super.key,
    required this.state,
    required this.now,
    required this.color,
    required this.onSend,
    required this.onRetry,
    this.online = true,
    this.asOf,
    this.busy = false,
    this.error,
    this.errorContestId,
  });

  final CompanionMatchesState state;
  final DateTime now;

  /// The event's own colour behind what comes next.
  final CatchSurfaceColor color;
  final void Function(EventContest contest, List<int> scores) onSend;
  final VoidCallback onRetry;
  final bool online;

  /// When the board was last known to be fresh.
  final DateTime? asOf;
  final bool busy;

  /// Why the score for the match [errorContestId] was not sent.
  final Object? error;
  final String? errorContestId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = state.board;
    switch (state.status) {
      case CompanionMatchesStatus.loading:
        return const CatchLoadingIndicator();
      case CompanionMatchesStatus.error:
        return CatchErrorState(
          title: l10n.guestMatchesFailedTitle,
          message: l10n.guestMatchesFailedBody,
          retryLabel: l10n.guestMatchesRetry,
          onRetry: onRetry,
          mode: CatchErrorStateMode.inline,
        );
      case CompanionMatchesStatus.notYet:
        return CatchSurface(
          child: CatchEmptyState(
            title: state.turns
                ? l10n.guestMatchesNoTurnTitle
                : l10n.guestMatchesNoMatchTitle,
            message: state.turns
                ? l10n.guestMatchesNoTurnBody
                : l10n.guestMatchesNoMatchBody,
          ),
        );
      case CompanionMatchesStatus.ready:
        break;
    }
    final tasks = state.tasks(now);
    final mine = state.mine;
    final own = state.own;
    final matches = [
      for (final contest in own)
        if (contest.stage != EventContestStage.turn) contest,
    ];
    return CatchStack(
      children: [
        if (!online)
          CatchNotice.inline(
            key: const ValueKey<String>('companion-matches-offline'),
            tone: CatchNoticeTone.warning,
            body: switch (asOf) {
              final asOf? => l10n.eventMatchesOfflineSince(
                time: AppTimeFormatters.time(asOf),
              ),
              null => l10n.eventMatchesOffline,
            },
          ),
        CompanionMatchesHeroSection(
          state: state,
          now: now,
          color: color,
          online: online,
          hasTasks: tasks.isNotEmpty,
        ),
        for (final task in tasks)
          CompanionScoreTaskSection(
            // A new score to answer starts from what was sent, not from what
            // this phone typed before.
            key: ValueKey<String>(
              'companion-score-${task.contest.id}-${task.step.name}',
            ),
            board: board!,
            task: task,
            busy: busy,
            error: task.contest.id == errorContestId ? error : null,
            onSend: (scores) => onSend(task.contest, scores),
          ),
        for (final team in state.playing)
          // Someone who plays alone is already named above.
          if (team.memberNames.length > 1)
            CatchSection(
              title: team.name,
              children: [
                for (final name in team.memberNames)
                  CatchIndexRow(
                    title: name,
                    titleMaxLines: 3,
                    density: CatchIndexRowSize.compact,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
        if (matches.isNotEmpty)
          CatchSection(
            title: l10n.guestMatchesYours,
            children: [
              for (final contest in matches)
                CatchIndexRow(
                  title: contestName(l10n, board!, contest),
                  titleMaxLines: 3,
                  body: board.placeOf(contest),
                  density: CatchIndexRowSize.compact,
                  onTap: null,
                  end: switch (_matchStatus(l10n, contest)) {
                    final status? => CatchRowEnd.value(status),
                    null => const CatchRowEnd.none(),
                  },
                ),
            ],
          ),
        for (final index in {for (final contest in own) ?contest.poolIndex})
          EventContestPoolSection(board: board!, index: index, mine: mine),
        if (board!.placings.isNotEmpty)
          EventContestPlacesSection(board: board, mine: mine)
        else if (board.hasTurns)
          CompanionStageOrderSection(board: board, mine: mine),
      ],
    );
  }
}

/// The one thing to know first: on now, what comes next, or how it ended.
class CompanionMatchesHeroSection extends StatelessWidget {
  const CompanionMatchesHeroSection({
    super.key,
    required this.state,
    required this.now,
    required this.color,
    required this.online,
    required this.hasTasks,
  });

  final CompanionMatchesState state;
  final DateTime now;
  final CatchSurfaceColor color;
  final bool online;
  final bool hasTasks;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = state.board!;
    final (
      :String kicker,
      :String title,
      :String body,
      :String? trailing,
    ) = switch (state.hero) {
      CompanionMatchesOnNow(:final contest) => (
        kicker: l10n.eventMatchesOnNow,
        title: contest.stage == EventContestStage.turn
            ? l10n.guestMatchesOnStageNow
            : board.placeOf(contest) ?? l10n.eventMatchesOnNow,
        body: contestName(l10n, board, contest),
        // Without a connection nobody can say whether it is still on.
        trailing: switch (online ? board.minutesLeft(contest, now) : null) {
          final minutes? => contestClock(l10n, minutes),
          null => null,
        },
      ),
      CompanionMatchesNext(:final contest) => _next(l10n, board, contest),
      CompanionMatchesPlace(:final placing) => (
        kicker: l10n.guestMatchesFinalPlace,
        title: l10n.guestMatchesPlaceOf(
          place: placing.place,
          count: board.entries.length,
        ),
        body: switch ((
          board.entry(placing.entryId)?.name ?? '',
          board.markOf(placing.entryId),
        )) {
          (final name, final mark?) => l10n.guestMatchesWithMark(
            name: name,
            mark: contestScore([mark]),
          ),
          (final name, null) => name,
        },
        trailing: null,
      ),
      CompanionMatchesTurnDone(:final contest) => (
        kicker: contestName(l10n, board, contest),
        title: l10n.guestMatchesTurnDone,
        body: l10n.guestMatchesTurnDoneBody,
        trailing: null,
      ),
      // A score that is waiting says enough by itself.
      CompanionMatchesNothingNext() when hasTasks => (
        kicker: '',
        title: '',
        body: '',
        trailing: null,
      ),
      CompanionMatchesNothingNext() => (
        kicker: '',
        title: l10n.guestMatchesNothingNextTitle,
        body: l10n.guestMatchesNothingNextBody,
        trailing: null,
      ),
      CompanionMatchesNotPlaying() => (
        kicker: '',
        title: '',
        body: l10n.guestMatchesNotPlaying,
        trailing: null,
      ),
    };
    if (body.isEmpty && title.isEmpty) return const SizedBox.shrink();
    if (title.isEmpty) {
      return CatchText(
        body,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      );
    }
    if (kicker.isEmpty) {
      return CatchSurface(
        child: CatchEmptyState(title: title, message: body),
      );
    }
    return CatchSurface(
      key: const ValueKey<String>('companion-matches-hero'),
      block: CatchSurfaceBlock.spotlight,
      color: color,
      child: CatchStack(
        gap: CatchStackGap.g8,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: CatchSpacing.s3,
            children: [
              CatchText(kicker, variant: CatchTextVariant.labelKicker),
              if (trailing != null)
                CatchText(
                  trailing,
                  variant: CatchTextVariant.labelKicker,
                  numeric: true,
                ),
            ],
          ),
          CatchText(title, variant: CatchTextVariant.displayLg),
          CatchText(body),
        ],
      ),
    );
  }
}

({String kicker, String title, String body, String? trailing}) _next(
  AppLocalizations l10n,
  EventContestBoard board,
  EventContest contest,
) {
  final at = AppTimeFormatters.time(contest.startsAt ?? board.startsAt);
  final court = board.placeOf(contest);
  return contest.stage == EventContestStage.turn
      ? (
          kicker: l10n.guestMatchesNextTurn,
          title: at,
          body: l10n.guestMatchesBefore(count: board.turnsBefore(contest)),
          trailing: null,
        )
      : (
          kicker: l10n.guestMatchesNextMatch,
          title: court == null
              ? at
              : l10n.guestMatchesCourtAt(court: court, time: at),
          body: contestName(l10n, board, contest),
          trailing: null,
        );
}

/// One match's score: entering it, answering the other side's, or waiting
/// for theirs.
class CompanionScoreTaskSection extends StatefulWidget {
  const CompanionScoreTaskSection({
    super.key,
    required this.board,
    required this.task,
    required this.busy,
    required this.onSend,
    this.error,
  });

  final EventContestBoard board;
  final CompanionScoreTask task;
  final bool busy;
  final ValueChanged<List<int>> onSend;

  /// Why the last score was not sent.
  final Object? error;

  @override
  State<CompanionScoreTaskSection> createState() =>
      _CompanionScoreTaskSectionState();
}

class _CompanionScoreTaskSectionState extends State<CompanionScoreTaskSection> {
  late final _entry = EventContestScoreEntry(
    widget.task.own ?? widget.task.theirs,
  );

  // A match that is on asks for its score by itself.
  late bool _editing = widget.task.step == CompanionScoreStep.enter;

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = widget.board;
    final task = widget.task;
    final contest = task.contest;
    final other = contestSide(l10n, board, contest.sides[1 - task.side]);
    final match = contestName(l10n, board, contest);
    if (_editing) {
      return CatchSurface(
        child: CatchStack(
          children: [
            CatchText(
              l10n.guestMatchesEnterTitle,
              variant: CatchTextVariant.titleBar,
            ),
            EventContestScoreSection(
              board: board,
              contest: contest,
              entry: _entry,
            ),
            CatchText(
              l10n.guestMatchesEnterNote(name: other),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (widget.error case final error?)
              CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
            CatchButton(
              key: const ValueKey<String>('companion-score-send'),
              label: l10n.guestMatchesSend,
              fullWidth: true,
              status: widget.busy
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: widget.busy ? null : _send,
            ),
            if (task.step != CompanionScoreStep.enter)
              CatchButton(
                label: l10n.guestMatchesCancel,
                variant: CatchButtonVariant.quiet,
                fullWidth: true,
                onPressed: () => setState(() => _editing = false),
              ),
          ],
        ),
      );
    }
    final theirs = task.theirs;
    if (task.step == CompanionScoreStep.confirm && theirs != null) {
      return CatchSurface(
        child: CatchStack(
          children: [
            CatchText(
              l10n.guestMatchesConfirmTitle,
              variant: CatchTextVariant.titleBar,
            ),
            CatchText(
              l10n.guestMatchesConfirmNote(name: other),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            for (final (index, side) in contest.sides.indexed)
              CatchIndexRow(
                title: contestSide(l10n, board, side),
                titleMaxLines: 3,
                density: CatchIndexRowSize.compact,
                onTap: null,
                end: CatchRowEnd.value('${theirs[index]}'),
              ),
            if (widget.error case final error?)
              CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
            CatchButton(
              key: const ValueKey<String>('companion-score-confirm'),
              label: l10n.guestMatchesConfirm,
              fullWidth: true,
              status: widget.busy
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: widget.busy ? null : () => widget.onSend(theirs),
            ),
            CatchButton(
              label: l10n.guestMatchesWrong,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => setState(() => _editing = true),
            ),
          ],
        ),
      );
    }
    final score = contestScore(task.own ?? const []);
    final (title, body) = switch (task.step) {
      CompanionScoreStep.unsent => (
        l10n.eventMatchesNotSent,
        l10n.guestMatchesUnsentBody(score: score),
      ),
      CompanionScoreStep.refused => (
        l10n.guestMatchesRefusedTitle,
        l10n.guestMatchesRefusedBody(score: score),
      ),
      CompanionScoreStep.disputed => (
        l10n.guestMatchesDisputedTitle,
        l10n.guestMatchesDisputedBody(
          own: score,
          theirs: contestScore(theirs ?? const []),
        ),
      ),
      _ => (
        l10n.guestMatchesWaiting(name: other),
        l10n.guestMatchesYouSent(score: score),
      ),
    };
    return CatchSurface(
      child: CatchStack(
        children: [
          CatchText(title, variant: CatchTextVariant.titleBar),
          CatchText(
            match,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchText(body),
          CatchButton(
            key: const ValueKey<String>('companion-score-change'),
            label: l10n.guestMatchesChange,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => setState(() => _editing = true),
          ),
        ],
      ),
    );
  }

  void _send() {
    final scores = _entry.read(context.l10n, widget.board, widget.task.contest);
    setState(() {});
    if (scores == null) return;
    widget.onSend(scores);
    if (widget.task.step != CompanionScoreStep.enter) {
      setState(() => _editing = false);
    }
  }
}

/// The stage order from the turn before the one that is on, with the
/// guest's own turn always in it.
class CompanionStageOrderSection extends StatefulWidget {
  const CompanionStageOrderSection({
    super.key,
    required this.board,
    required this.mine,
  });

  final EventContestBoard board;
  final Set<String> mine;

  /// The rows shown until the guest asks for all of them.
  static const int shown = 8;

  @override
  State<CompanionStageOrderSection> createState() =>
      _CompanionStageOrderSectionState();
}

class _CompanionStageOrderSectionState
    extends State<CompanionStageOrderSection> {
  var _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = widget.board;
    const shown = CompanionStageOrderSection.shown;
    final turns = [...board.contests]
      ..sort((a, b) => a.order.compareTo(b.order));
    final next = turns.indexWhere(
      (turn) =>
          turn.status == EventContestStatus.called ||
          turn.status == EventContestStatus.scheduled,
    );
    final last = turns.length > shown ? turns.length - shown : 0;
    final start = (next < 0 ? turns.length : next - 1).clamp(0, last);
    bool isMine(EventContest turn) =>
        turn.sideEntryIds.any(widget.mine.contains);
    final rows = [
      for (final (index, turn) in turns.indexed)
        if (_all || index >= start && index < start + shown || isMine(turn))
          CatchIndexRow(
            title: contestName(l10n, board, turn),
            titleMaxLines: 3,
            rank: index + 1,
            density: CatchIndexRowSize.compact,
            selected: isMine(turn),
            onTap: null,
            end: CatchRowEnd.value(switch (turn.status) {
              EventContestStatus.called => l10n.eventMatchesOnStage,
              EventContestStatus.scheduled => AppTimeFormatters.time(
                turn.startsAt ?? board.startsAt,
              ),
              EventContestStatus.cancelled => l10n.guestMatchesDidNotPlay,
              _ => l10n.sharedStatusDone,
            }),
          ),
    ];
    return CatchSection(
      title: l10n.eventMatchesStageOrder,
      action: rows.length < turns.length
          ? CatchSectionAction(
              label: l10n.guestMatchesAll(count: turns.length),
              onPressed: () => setState(() => _all = true),
            )
          : null,
      children: rows,
    );
  }
}

String? _matchStatus(AppLocalizations l10n, EventContest contest) =>
    switch (contest.status) {
      _ when contest.scores != null => contestScore(contest.scores!),
      EventContestStatus.called => l10n.eventMatchesOnNow,
      EventContestStatus.scheduled => switch (contest.startsAt) {
        final at? => AppTimeFormatters.time(at),
        null => null,
      },
      EventContestStatus.reported ||
      EventContestStatus.disputed => l10n.guestMatchesNotAgreed,
      EventContestStatus.walkover ||
      EventContestStatus.cancelled => l10n.guestMatchesDidNotPlay,
      EventContestStatus.waiting || EventContestStatus.finished => null,
    };
