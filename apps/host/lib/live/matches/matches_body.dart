import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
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
    this.change = (running: null, failure: null, leftOut: 0),
  });

  final HostMatchesState state;
  final DateTime now;

  /// When the event itself starts and ends.
  final DateTime startsAt;
  final DateTime endsAt;
  final HostMatchesActions actions;

  /// Needs you now, with these rows first.
  final Widget Function(List<Widget> rows) needs;

  /// Message everyone and Event tools, with these rows first.
  final Widget Function(List<Widget> rows) footer;
  final bool online;

  /// The last moment the board was known to be fresh, once offline.
  final DateTime? asOf;

  /// The change on its way, or why the last one did not go through.
  final HostMatchesChange change;

  /// Whether the change on its way was asked for on the row of [id].
  bool runsAt(HostMatchesSpot spot, String id) =>
      change.running == (spot: spot, target: id);

  /// Why the last change asked for on the row of [id] failed.
  Object? failureOf(HostMatchesSpot spot, String id) =>
      change.failure?.target == id ? failureAt(spot) : null;

  /// Why the last change asked for at [spot] failed, unless one of the rows
  /// [except] says it.
  Object? failureAt(
    HostMatchesSpot spot, {
    Iterable<String> except = const [],
  }) => switch (change.failure) {
    final failure?
        when failure.spot == spot && !except.contains(failure.target) =>
      failure.error,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = state.board;
    if (board == null) {
      return HostMatchesBeforeBody(
        view: this,
        sample: HostMatchesBody(
          state: HostMatchesState.sample,
          // A page that loads runs no clock.
          now: HostMatchesState.sample.board!.startsAt,
          startsAt: startsAt,
          endsAt: endsAt,
          actions: actions,
          needs: needs,
          footer: footer,
        ),
      );
    }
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
    final leftOut = change.leftOut == 0
        ? null
        : HostMatchesLeftOutNotice(count: change.leftOut);
    final needsYou = needs([
      if (failureAt(
            HostMatchesSpot.needs,
            except: [for (final need in state.needs) need.contest.id],
          )
          case final error?)
        CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
      for (final need in state.needs) ...[
        if (failureOf(HostMatchesSpot.needs, need.contest.id) case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        HostMatchesNeedRow(view: this, need: need),
      ],
    ]);
    final missing = state.missing(now).isEmpty && state.noShows.isEmpty
        ? null
        : HostMatchesMissingSection(view: this);
    final onNow = CatchSection(
      title: board.hasTurns ? l10n.eventMatchesOnStage : l10n.eventMatchesOnNow,
      children: [
        if (failureAt(
              HostMatchesSpot.places,
              except: [for (final place in state.places) ?place.on?.id],
            )
            case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        for (final place in state.places) ...[
          if (failureOf(HostMatchesSpot.places, place.on?.id ?? '')
              case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          HostMatchesPlaceRow(view: this, place: place),
        ],
      ],
    );
    final upNext = HostMatchesUpNextSection(view: this);
    final finish = HostMatchesFinishSection(view: this);
    final done = HostMatchesDoneSection(view: this);
    final tools = footer([
      CatchLinkRow(
        key: const ValueKey<String>('host-matches-links'),
        title: board.isJudged
            ? l10n.hostMatchesShareTitle
            : l10n.hostMatchesScreen,
        icon: CatchIcons.share,
        onTap: actions.onLinks,
      ),
    ]);
    final redraw = board.shown && !board.hasBegun
        ? CatchStack(
            children: [
              ?leftOut,
              if (failureAt(HostMatchesSpot.draw) case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              CatchButton(
                key: const ValueKey<String>('host-matches-redraw'),
                label: l10n.hostMatchesRedraw,
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                status: change.running?.spot == HostMatchesSpot.draw
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: actions.onRedraw,
              ),
            ],
          )
        : null;
    // While one change is on its way the board keeps its look and waits; what
    // scrolls stands around that.
    final waits = change.running != null;
    // The side column shows by the width the page itself has.
    return CatchViewport.box(
      builder: (context, page) {
        final wide = CatchPageBody.hasAsideAt(page.width);
        final top = [?offline, if (redraw == null) ?leftOut];
        return AbsorbPointer(
          absorbing: waits,
          child: wide
              ? CatchPageBody.sections(
                  [...top, onNow, upNext, done],
                  aside: [needsYou, ?missing, finish, ?redraw, tools],
                )
              : CatchPageBody.sections([
                  ...top,
                  needsYou,
                  onNow,
                  upNext,
                  ?missing,
                  finish,
                  done,
                  ?redraw,
                  tools,
                ]),
        );
      },
    );
  }
}

/// Before a draw: loading, unable to load, or the one thing the draw needs.
class HostMatchesBeforeBody extends StatelessWidget {
  const HostMatchesBeforeBody({
    super.key,
    required this.view,
    required this.sample,
  });

  final HostMatchesBody view;

  /// The board as it will look, for the outlines while it loads.
  final HostMatchesBody sample;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (view.state.status == HostMatchesStatus.loading) {
      return CatchSkeleton.content(child: sample);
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
    return CatchDataBody<HostMatchesState>(
      data: view.state.status == HostMatchesStatus.error
          ? CatchData.failed(
              CatchErrorState(
                title: l10n.hostMatchesErrorTitle,
                message: l10n.hostLiveErrorBody,
                retryLabel: l10n.hostLiveRetry,
                onRetry: view.actions.onRetry,
              ),
            )
          : CatchData.ready(view.state),
      sample: HostMatchesState.sample,
      sectionsBuilder: (_) => [
        CatchEmptyState(
          icon: switch (view.state.status) {
            HostMatchesStatus.nobody => CatchIcons.people,
            HostMatchesStatus.noCourts => CatchIcons.location,
            HostMatchesStatus.noTeams => CatchIcons.people,
            _ => CatchIcons.rules,
          },
          title: title,
          message: body,
          actions: [
            if (action != null)
              CatchButton(
                label: action.label,
                status: view.change.running?.spot == HostMatchesSpot.courts
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: action.onPressed,
              ),
          ],
        ),
        if (view.failureAt(HostMatchesSpot.courts) case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        if (view.change.leftOut > 0)
          HostMatchesLeftOutNotice(count: view.change.leftOut),
        view.needs(const []),
        view.footer(const []),
      ],
    );
  }
}

/// Who the last draw left out, for as long as it is the last one.
class HostMatchesLeftOutNotice extends StatelessWidget {
  const HostMatchesLeftOutNotice({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    tone: CatchNoticeTone.warning,
    body: context.l10n.hostMatchesLeftOut(count: count),
  );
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
    return CatchTaskRow.action(
      key: ValueKey<String>('host-matches-need-${contest.id}'),
      title: contestName(l10n, board, contest),
      support: switch (need.refused) {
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
      tone: CatchIndexRowTone.warning,
      action: CatchRowEndAction(
        label: l10n.hostMatchesCheck,
        busy: view.runsAt(HostMatchesSpot.needs, contest.id),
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
      return CatchFactRow(
        key: key,
        label: place.place.label,
        value: [
          l10n.hostMatchesFree,
          if (next == null)
            l10n.hostMatchesNothingNext
          else
            l10n.hostMatchesFreeNext(match: contestName(l10n, board, next)),
        ].join(' · '),
      );
    }
    final waiting = view.state.waitingFor(on);
    final left = board.minutesLeft(on, view.now);
    final startsAt = on.startsAt;
    final turn = on.stage == EventContestStage.turn;
    return CatchLinkRow(
      key: key,
      title: turn ? contestName(l10n, board, on) : place.place.label,
      support: [
        if (turn)
          contestPart(l10n, board, on)
        else
          contestName(l10n, board, on),
        if (waiting != null) _notSent(l10n, waiting),
      ].join('\n'),
      busy: view.runsAt(HostMatchesSpot.places, on.id),
      onTap: () => view.actions.onCheck(on),
      badge: view.online && left != null && left < 0
          ? CatchIndexRowBadge(
              label: contestClock(l10n, left),
              tone: CatchBadgeTone.warning,
            )
          : null,
      value: switch (left) {
        _ when !view.online && startsAt != null => contestStarted(
          l10n,
          startsAt,
        ),
        final left? when left >= 0 => contestClock(l10n, left),
        _ => null,
      },
    );
  }
}

/// Everything still to call, soonest first.
class HostMatchesUpNextSection extends StatefulWidget {
  const HostMatchesUpNextSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  State<HostMatchesUpNextSection> createState() =>
      _HostMatchesUpNextSectionState();
}

class _HostMatchesUpNextSectionState extends State<HostMatchesUpNextSection> {
  static const _shown = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final l10n = context.l10n;
    final board = view.state.board!;
    final upNext = board.upNext;
    final shown = _all ? upNext : upNext.take(_shown).toList();
    final hidden = upNext.length - shown.length;
    final timed = upNext.every((contest) => contest.startsAt != null);
    return CatchSection(
      title: l10n.eventMatchesUpNext,
      note: board.shown ? null : l10n.hostFormatsOnlyYouSee,
      empty: l10n.hostMatchesUpNextNone,
      more: hidden == 0
          ? null
          : CatchSectionMore(
              label: l10n.phoneImportShowMore(count: hidden),
              onPressed: () => setState(() => _all = true),
            ),
      children: [
        if (view.failureAt(HostMatchesSpot.upNext) case final error?)
          CatchLocalizedErrorBanner(
            error,
            title: switch (board.contest(view.change.failure?.target)) {
              final contest? => contestName(l10n, board, contest),
              null => null,
            },
            context: AppErrorContext.event,
          ),
        if (shown.isNotEmpty)
          CatchTimelineList(
            steps: [
              for (final contest in shown)
                CatchSectionStep(
                  title: board.hasTurns
                      ? contestName(l10n, board, contest)
                      : board.placeOf(contest) ??
                            contestPart(l10n, board, contest),
                  subtitle: board.hasTurns
                      ? contestPart(l10n, board, contest)
                      : contestName(l10n, board, contest),
                  time: timed
                      ? AppTimeFormatters.clock(contest.startsAt!)
                      : null,
                  status: CatchSectionStepStatus.next,
                  onTap: () => view.actions.onPlan(contest),
                ),
            ],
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
        if (view.failureAt(
              HostMatchesSpot.missing,
              except: [
                for (final one in missing) one.entry.entryId,
                for (final entry in gone) entry.entryId,
              ],
            )
            case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        for (final one in missing) ...[
          if (view.failureOf(HostMatchesSpot.missing, one.entry.entryId)
              case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          CatchTaskRow.action(
            key: ValueKey<String>('host-matches-missing-${one.entry.entryId}'),
            title: one.entry.name,
            support: one.contest.status == EventContestStatus.called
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
            action: CatchRowEndAction(
              label: l10n.eventMatchesNoShow,
              busy: view.runsAt(HostMatchesSpot.missing, one.entry.entryId),
              onPressed: () => view.actions.onNoShow(one.entry),
            ),
          ),
        ],
        for (final entry in gone) ...[
          if (view.failureOf(HostMatchesSpot.missing, entry.entryId)
              case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          CatchFactRow(
            key: ValueKey<String>('host-matches-gone-${entry.entryId}'),
            label: entry.name,
            value: l10n.hostMatchesMarkedNoShow,
            action: board.revealed
                ? null
                : CatchRowEndAction(
                    label: l10n.hostMatchesUndo,
                    busy: view.runsAt(HostMatchesSpot.missing, entry.entryId),
                    onPressed: () => view.actions.onRestore(entry),
                  ),
          ),
        ],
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
              onPressed: view.change.running?.spot == HostMatchesSpot.finish
                  ? null
                  : view.actions.onBringForward,
            )
          : null,
      children: [
        if (view.failureAt(HostMatchesSpot.finish) case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        CatchFactRow(
          label: board.hasTurns
              ? l10n.hostMatchesLastTurn
              : l10n.hostMatchesLastMatch,
          value: [
            AppTimeFormatters.time(board.endsAt),
            if (over > Duration.zero)
              l10n.hostMatchesAfterEnd(minutes: over.inMinutes)
            else
              l10n.hostMatchesBeforeEnd(minutes: -over.inMinutes),
          ].join(' · '),
        ),
      ],
    );
  }
}

/// What is over, the latest first.
class HostMatchesDoneSection extends StatefulWidget {
  const HostMatchesDoneSection({super.key, required this.view});

  final HostMatchesBody view;

  @override
  State<HostMatchesDoneSection> createState() => _HostMatchesDoneSectionState();
}

class _HostMatchesDoneSectionState extends State<HostMatchesDoneSection> {
  static const _shown = 2;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = widget.view;
    final done = view.state.done;
    final shown = _all ? done : done.take(_shown).toList();
    final hidden = done.length - shown.length;
    return CatchSection(
      title: l10n.sharedStatusDone,
      empty: l10n.hostMatchesDoneNone,
      more: hidden == 0
          ? null
          : CatchSectionMore(
              label: l10n.phoneImportShowMore(count: hidden),
              onPressed: () => setState(() => _all = true),
            ),
      children: [
        if (view.failureAt(
              HostMatchesSpot.done,
              except: [for (final contest in shown) contest.id],
            )
            case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        for (final contest in shown) ...[
          if (view.failureOf(HostMatchesSpot.done, contest.id)
              case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
          HostMatchesDoneRow(view: view, contest: contest),
        ],
      ],
    );
  }
}

/// One that is over, with its score or mark; it opens what can be corrected.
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
    final key = ValueKey<String>('host-matches-done-${contest.id}');
    final name = contestName(l10n, board, contest);
    final waiting = view.state.waitingFor(contest);
    final turn = contest.stage == EventContestStage.turn;
    final where = [
      if (!turn) ?board.placeOf(contest),
      contestPart(l10n, board, contest),
    ].join(' · ');
    final mark = turn ? view.state.markOf(contest) : null;
    return switch (contest.status) {
      EventContestStatus.finished ||
      EventContestStatus.reported => CatchLinkRow(
        key: key,
        title: name,
        support: [
          where,
          if (waiting != null) _notSent(l10n, waiting),
        ].join('\n'),
        value: mark != null
            ? contestScore([mark])
            : !turn && contest.scores != null
            ? contestScore(contest.scores!)
            : null,
        busy: view.runsAt(HostMatchesSpot.done, contest.id),
        onTap: () => view.actions.onCheck(contest),
      ),
      final status => CatchFactRow(
        key: key,
        label: name,
        value: [
          if (status == EventContestStatus.walkover)
            l10n.eventMatchesNoShow
          else if (status == EventContestStatus.cancelled)
            l10n.hostMatchesCancelled,
          where,
        ].join(' · '),
      ),
    };
  }
}

String _notSent(AppLocalizations l10n, EventContestUnsent send) =>
    '${contestScore(send.scores)} · ${l10n.eventMatchesNotSent}';

DateTime _minute(DateTime at) =>
    DateTime(at.year, at.month, at.day, at.hour, at.minute);
