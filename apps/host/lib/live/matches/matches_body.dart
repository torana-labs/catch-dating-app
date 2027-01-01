import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the live board's rows and buttons do.
class HostMatchesActions {
  const HostMatchesActions({
    required this.onRetry,
    required this.onCourts,
    required this.onTeams,
    required this.onShare,
    required this.onCheck,
    required this.onPlan,
    required this.onNoShow,
    required this.onRestore,
    required this.onBringForward,
    required this.onRedraw,
    required this.onLinks,
  });

  final VoidCallback onRetry;
  final VoidCallback onCourts;
  final VoidCallback onTeams;
  final VoidCallback onShare;

  /// Opens the score of a match, or the marks of a turn.
  final ValueChanged<EventContest> onCheck;

  /// Opens where and when one that has not begun is.
  final ValueChanged<EventContest> onPlan;
  final ValueChanged<EventContestEntry> onNoShow;
  final ValueChanged<EventContestEntry> onRestore;
  final VoidCallback onBringForward;
  final VoidCallback onRedraw;
  final VoidCallback onLinks;
}

/// The live board of an event that runs on matches or stage turns: what
/// needs the host, each court, what comes next, who is missing, when it ends
/// and what is over. On an expanded window what needs the host sits beside
/// the courts. Before a draw it says the one thing the draw still needs.
class HostMatchesBody extends StatelessWidget {
  const HostMatchesBody({
    super.key,
    required this.state,
    required this.now,
    required this.startsAt,
    required this.endsAt,
    required this.actions,
    required this.needs,
    required this.footer,
    this.online = true,
    this.asOf,
    this.busy = false,
  });

  final HostMatchesState state;
  final DateTime now;

  /// When the event itself starts and ends.
  final DateTime startsAt;
  final DateTime endsAt;
  final HostMatchesActions actions;

  /// Needs you now, with these rows first.
  final Widget Function(List<Widget> rows) needs;

  /// Message everyone and Night tools.
  final Widget footer;
  final bool online;

  /// The last moment the board was known to be fresh, once offline.
  final DateTime? asOf;

  /// A change is on its way, so nothing else can be changed.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = state.board;
    if (board == null) return HostMatchesBeforeSection(view: this);
    final offline = online
        ? null
        : CatchNotice.inline(
            key: const ValueKey<String>('host-matches-offline'),
            tone: CatchNoticeTone.warning,
            body: switch (asOf) {
              final asOf? => l10n.eventMatchesOfflineSince(
                time: AppTimeFormatters.time(asOf),
              ),
              null => l10n.eventMatchesOffline,
            },
          );
    final needsYou = needs([
      for (final need in state.needs)
        HostMatchesNeedRow(view: this, need: need),
    ]);
    final missing = state.missing(now).isEmpty && state.noShows.isEmpty
        ? null
        : HostMatchesMissingSection(view: this);
    final onNow = CatchSection(
      title: board.hasTurns ? l10n.eventMatchesOnStage : l10n.eventMatchesOnNow,
      children: [
        for (final place in state.places)
          HostMatchesPlaceRow(view: this, place: place),
      ],
    );
    final upNext = HostMatchesUpNextSection(view: this);
    final done = HostMatchesDoneSection(view: this);
    final links = CatchSection(
      children: [
        CatchIndexRow(
          key: const ValueKey<String>('host-matches-links'),
          title: board.isJudged
              ? l10n.hostMatchesShareTitle
              : l10n.hostMatchesScreen,
          onTap: actions.onLinks,
          end: const CatchRowEnd.opens(),
        ),
      ],
    );
    final redraw = board.shown && !board.hasBegun
        ? CatchButton(
            key: const ValueKey<String>('host-matches-redraw'),
            label: l10n.hostMatchesRedraw,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: busy ? null : actions.onRedraw,
          )
        : null;
    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.operations,
          children: [
            CatchPane(
              child: CatchStack(
                gap: CatchStackGap.g20,
                children: [?offline, onNow, upNext, done],
              ),
            ),
            CatchPane(
              child: CatchStack(
                gap: CatchStackGap.g20,
                children: [
                  needsYou,
                  ?missing,
                  HostMatchesFinishSection(view: this),
                  links,
                  ?redraw,
                  footer,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          ?offline,
          needsYou,
          onNow,
          upNext,
          ?missing,
          HostMatchesFinishSection(view: this),
          done,
          links,
          ?redraw,
          footer,
        ],
      ),
    );
  }
}

/// Before a draw: loading, unable to load, or the one thing the draw needs.
class HostMatchesBeforeSection extends StatelessWidget {
  const HostMatchesBeforeSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (view.state.status == HostMatchesStatus.loading) {
      return const CatchPageBody(child: CatchLoadingIndicator());
    }
    if (view.state.status == HostMatchesStatus.error) {
      return CatchPageBody(
        child: CatchErrorState(
          title: l10n.hostMatchesErrorTitle,
          message: l10n.hostLiveErrorBody,
          retryLabel: l10n.hostLiveRetry,
          onRetry: view.actions.onRetry,
        ),
      );
    }
    final turns = !(view.state.plan?.progression?.kind.hasMatches ?? false);
    final (title, body, action) = switch (view.state.status) {
      HostMatchesStatus.nobody => (
        l10n.hostMatchesNobodyTitle,
        l10n.hostMatchesNobodyBody,
        (label: l10n.hostMatchesShareEvent, onPressed: view.actions.onShare),
      ),
      HostMatchesStatus.noCourts => (
        l10n.hostMatchesNoCourtsTitle,
        l10n.hostMatchesNoCourtsBody,
        (label: l10n.hostMatchesAddCourts, onPressed: view.actions.onCourts),
      ),
      HostMatchesStatus.noTeams => (
        l10n.hostMatchesNoTeamsTitle,
        l10n.hostMatchesNoTeamsBody,
        (label: l10n.hostMatchesMakeTeams, onPressed: view.actions.onTeams),
      ),
      // The dock plans them.
      _ => (
        turns ? l10n.hostMatchesTurnsReadyTitle : l10n.hostMatchesReadyTitle,
        turns ? l10n.hostMatchesTurnsReadyBody : l10n.hostMatchesReadyBody,
        null,
      ),
    };
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchEmptyState(
            title: title,
            message: body,
            actions: [
              if (action != null)
                CatchButton(label: action.label, onPressed: action.onPressed),
            ],
          ),
          view.needs(const []),
          view.footer,
        ],
      ),
    );
  }
}

/// A score or a turn only the host can settle.
class HostMatchesNeedRow extends StatelessWidget {
  const HostMatchesNeedRow({super.key, required this.view, required this.need});

  final HostMatchesBody view;
  final HostMatchesNeed need;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = view.state.board!;
    final contest = need.contest;
    final place = board.placeOf(contest);
    final reports = contest.reports;
    return CatchIndexRow(
      key: ValueKey<String>('host-matches-need-${contest.id}'),
      title: contestName(l10n, board, contest),
      titleMaxLines: 3,
      body: switch (need.refused) {
        final send? => l10n.hostMatchesRefused(
          score: contestScore(send.scores),
        ),
        null when contest.stage == EventContestStage.turn =>
          l10n.hostMatchesMarks(count: 0, mark: ''),
        null when reports.length > 1 => l10n.hostMatchesDisputed(
          first: contestScore(reports.first.scores),
          second: contestScore(reports.last.scores),
        ),
        null when reports.isNotEmpty && place != null =>
          l10n.hostMatchesSentFrom(
            score: contestScore(reports.first.scores),
            place: place,
          ),
        null => contestPart(l10n, board, contest),
      },
      marker: CatchIndexRowTone.warning,
      onTap: null,
      end: CatchRowEnd.action(
        label: l10n.hostMatchesCheck,
        onPressed: () => view.actions.onCheck(contest),
      ),
    );
  }
}

/// A court or the stage: who is on it, or that it is free.
class HostMatchesPlaceRow extends StatelessWidget {
  const HostMatchesPlaceRow({
    super.key,
    required this.view,
    required this.place,
  });

  final HostMatchesBody view;
  final HostMatchesPlace place;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = view.state.board!;
    final on = place.on;
    final key = ValueKey<String>('host-matches-place-${place.place.id}');
    if (on == null) {
      final next = place.next;
      return CatchIndexRow(
        key: key,
        title: place.place.label,
        titleMaxLines: 2,
        body: next == null
            ? l10n.hostMatchesNothingNext
            : l10n.hostMatchesFreeNext(match: contestName(l10n, board, next)),
        onTap: null,
        end: CatchRowEnd.value(
          l10n.hostMatchesFree,
          tone: CatchIndexRowTone.success,
        ),
      );
    }
    final waiting = view.state.waitingFor(on);
    final left = board.minutesLeft(on, view.now);
    final startsAt = on.startsAt;
    final turn = on.stage == EventContestStage.turn;
    return CatchIndexRow(
      key: key,
      title: turn ? contestName(l10n, board, on) : place.place.label,
      titleMaxLines: 3,
      body: turn ? contestPart(l10n, board, on) : contestName(l10n, board, on),
      meta: waiting == null ? null : _notSent(l10n, waiting),
      onTap: () => view.actions.onCheck(on),
      end: switch (left) {
        _ when !view.online && startsAt != null => CatchRowEnd.value(
          contestStarted(l10n, startsAt),
        ),
        final left? => CatchRowEnd.value(
          contestClock(l10n, left),
          tone: contestClockTone(left),
        ),
        null => const CatchRowEnd.opens(),
      },
    );
  }
}

/// Everything still to call, soonest first.
class HostMatchesUpNextSection extends StatelessWidget {
  const HostMatchesUpNextSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = view.state.board!;
    final upNext = board.upNext;
    return HostMatchesFoldedSection(
      title: l10n.eventMatchesUpNext,
      shown: 3,
      note: board.shown ? null : l10n.hostFormatsOnlyYouSee,
      empty: l10n.hostMatchesUpNextNone,
      children: [
        for (final contest in upNext)
          CatchIndexRow(
            key: ValueKey<String>('host-matches-next-${contest.id}'),
            title: board.hasTurns
                ? contestName(l10n, board, contest)
                : board.placeOf(contest) ?? contestPart(l10n, board, contest),
            titleMaxLines: 3,
            body: board.hasTurns
                ? contestPart(l10n, board, contest)
                : contestName(l10n, board, contest),
            onTap: view.busy ? null : () => view.actions.onPlan(contest),
            end: switch (contest.startsAt) {
              final startsAt? => CatchRowEnd.value(
                AppTimeFormatters.time(startsAt),
              ),
              null => const CatchRowEnd.opens(),
            },
          ),
      ],
    );
  }
}

/// Who is due soon and not here, and who was marked as a no-show.
class HostMatchesMissingSection extends StatelessWidget {
  const HostMatchesMissingSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = view.state.board!;
    final missing = view.state.missing(view.now);
    final gone = view.state.noShows;
    return CatchSection(
      title: l10n.hostMatchesNotHere,
      children: [
        for (final one in missing)
          CatchIndexRow(
            key: ValueKey<String>('host-matches-missing-${one.entry.entryId}'),
            title: one.entry.name,
            titleMaxLines: 3,
            body: one.contest.status == EventContestStatus.called
                ? l10n.hostMatchesCheckedInNow(
                    here: one.here,
                    people: one.people,
                    place: board.placeOf(one.contest) ?? '',
                  )
                : l10n.hostMatchesCheckedIn(
                    here: one.here,
                    people: one.people,
                    time: AppTimeFormatters.time(
                      one.contest.startsAt ?? board.startsAt,
                    ),
                  ),
            onTap: null,
            end: CatchRowEnd.action(
              label: l10n.eventMatchesNoShow,
              onPressed: view.busy
                  ? null
                  : () => view.actions.onNoShow(one.entry),
            ),
          ),
        for (final entry in gone)
          CatchIndexRow(
            key: ValueKey<String>('host-matches-gone-${entry.entryId}'),
            title: entry.name,
            titleMaxLines: 3,
            subtitle: l10n.hostMatchesMarkedNoShow,
            emphasis: CatchIndexRowEmphasis.done,
            onTap: null,
            end: board.revealed
                ? const CatchRowEnd.none()
                : CatchRowEnd.action(
                    label: l10n.hostMatchesUndo,
                    onPressed: view.busy
                        ? null
                        : () => view.actions.onRestore(entry),
                  ),
          ),
      ],
    );
  }
}

/// When the last match or turn is planned to end.
class HostMatchesFinishSection extends StatelessWidget {
  const HostMatchesFinishSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = view.state.board!;
    // Both ends show to the minute, so the difference does too.
    final over = _minute(board.endsAt).difference(_minute(view.endsAt));
    return CatchSection(
      title: l10n.hostMatchesFinishTime,
      action: view.state.canBringForward(view.now, eventStart: view.startsAt)
          ? CatchSectionAction(
              label: l10n.hostMatchesBringForward,
              onPressed: view.busy ? null : view.actions.onBringForward,
            )
          : null,
      children: [
        CatchIndexRow(
          title: board.hasTurns
              ? l10n.hostMatchesLastTurn
              : l10n.hostMatchesLastMatch,
          titleMaxLines: 2,
          body: over > Duration.zero
              ? l10n.hostMatchesAfterEnd(minutes: over.inMinutes)
              : l10n.hostMatchesBeforeEnd(minutes: -over.inMinutes),
          onTap: null,
          end: CatchRowEnd.value(AppTimeFormatters.time(board.endsAt)),
        ),
      ],
    );
  }
}

/// What is over, the latest first.
class HostMatchesDoneSection extends StatelessWidget {
  const HostMatchesDoneSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final done = view.state.done;
    return HostMatchesFoldedSection(
      title: l10n.sharedStatusDone,
      shown: 2,
      empty: l10n.hostMatchesDoneNone,
      children: [
        for (final contest in done)
          HostMatchesDoneRow(view: view, contest: contest),
      ],
    );
  }
}

/// One that is over, with its score or mark.
class HostMatchesDoneRow extends StatelessWidget {
  const HostMatchesDoneRow({
    super.key,
    required this.view,
    required this.contest,
  });

  final HostMatchesBody view;
  final EventContest contest;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = view.state.board!;
    final waiting = view.state.waitingFor(contest);
    final turn = contest.stage == EventContestStage.turn;
    final place = turn ? null : board.placeOf(contest);
    final part = contestPart(l10n, board, contest);
    final mark = turn ? view.state.markOf(contest) : null;
    final opens =
        contest.status == EventContestStatus.finished ||
        contest.status == EventContestStatus.reported;
    return CatchIndexRow(
      key: ValueKey<String>('host-matches-done-${contest.id}'),
      title: contestName(l10n, board, contest),
      titleMaxLines: 3,
      body: place == null ? part : '$place · $part',
      meta: waiting == null ? null : _notSent(l10n, waiting),
      onTap: opens ? () => view.actions.onCheck(contest) : null,
      end: CatchRowEnd.value(switch (contest.status) {
        EventContestStatus.walkover => l10n.eventMatchesNoShow,
        EventContestStatus.cancelled => l10n.hostMatchesCancelled,
        _ when mark != null => contestScore([mark]),
        _ when !turn && contest.scores != null => contestScore(contest.scores!),
        _ => null,
      }),
    );
  }
}

/// A section that shows its first rows until the host asks for all of them.
class HostMatchesFoldedSection extends StatefulWidget {
  const HostMatchesFoldedSection({
    super.key,
    required this.title,
    required this.empty,
    required this.shown,
    required this.children,
    this.note,
  });

  final String title;
  final String empty;
  final String? note;
  final int shown;
  final List<Widget> children;

  @override
  State<HostMatchesFoldedSection> createState() =>
      _HostMatchesFoldedSectionState();
}

class _HostMatchesFoldedSectionState extends State<HostMatchesFoldedSection> {
  var _all = false;

  @override
  Widget build(BuildContext context) {
    final rows = widget.children;
    final folded = !_all && rows.length > widget.shown;
    return CatchSection(
      title: widget.title,
      note: widget.note,
      action: folded
          ? CatchSectionAction(
              label: context.l10n.hostMatchesAll(count: rows.length),
              onPressed: () => setState(() => _all = true),
            )
          : null,
      empty: widget.empty,
      children: folded ? rows.sublist(0, widget.shown) : rows,
    );
  }
}

String _notSent(AppLocalizations l10n, EventContestUnsent send) =>
    '${contestScore(send.scores)} · ${l10n.eventMatchesNotSent}';

DateTime _minute(DateTime at) =>
    DateTime(at.year, at.month, at.day, at.hour, at.minute);
