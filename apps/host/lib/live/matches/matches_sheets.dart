import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What the host decided in a sheet about one match or turn.
sealed class HostMatchesDecision {
  const HostMatchesDecision();
}

final class HostMatchesScored extends HostMatchesDecision {
  const HostMatchesScored(this.scores);
  final List<int> scores;
}

final class HostMatchesNoShow extends HostMatchesDecision {
  const HostMatchesNoShow(this.entry);
  final EventContestEntry entry;
}

final class HostMatchesReopened extends HostMatchesDecision {
  const HostMatchesReopened();
}

final class HostMatchesForgot extends HostMatchesDecision {
  const HostMatchesForgot(this.send);
  final EventContestUnsent send;
}

/// Ends the turn on stage without calling another.
final class HostMatchesTurnEnded extends HostMatchesDecision {
  const HostMatchesTurnEnded();
}

final class HostMatchesCalled extends HostMatchesDecision {
  const HostMatchesCalled({this.resourceUnitId});
  final String? resourceUnitId;
}

final class HostMatchesMoved extends HostMatchesDecision {
  const HostMatchesMoved({this.resourceUnitId, this.startsAt});
  final String? resourceUnitId;
  final DateTime? startsAt;
}

/// Swaps a turn with the one before or after it.
final class HostMatchesReordered extends HostMatchesDecision {
  const HostMatchesReordered({required this.later});
  final bool later;
}

/// One match's score: entering it, settling what the sides sent, or
/// correcting it. Marking a no-show and putting it back in the schedule are
/// here too. It pops a [HostMatchesDecision].
class HostMatchesScoreSheet extends StatefulWidget {
  const HostMatchesScoreSheet({
    super.key,
    required this.board,
    required this.contest,
    this.send,
  });

  final EventContestBoard board;
  final EventContest contest;

  /// A score for this match that has not reached the server.
  final EventContestUnsent? send;

  @override
  State<HostMatchesScoreSheet> createState() => _HostMatchesScoreSheetState();
}

class _HostMatchesScoreSheetState extends State<HostMatchesScoreSheet> {
  late final List<int>? _entered =
      widget.send?.scores ??
      widget.contest.scores?.map((score) => score.toInt()).toList() ??
      widget.contest.reports.firstOrNull?.scores;
  late final _fields = [
    for (final index in [0, 1])
      TextEditingController(text: _entered?[index].toString() ?? ''),
  ];
  String? _problem;

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = widget.board;
    final contest = widget.contest;
    final reports = contest.reports;
    final send = widget.send;
    final under = [
      ?board.placeOf(contest),
      l10n.contestPart(board, contest),
    ].join(' · ');
    return CatchSheet.standard(
      title: _entered == null
          ? l10n.hostMatchesScoreEnter
          : l10n.hostMatchesScoreTitle,
      subtitle: under,
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        label: l10n.hostMatchesScoreConfirm,
        onPressed: _confirm,
      ),
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          if (reports.isNotEmpty)
            CatchSection(
              children: [
                for (final report in reports)
                  CatchIndexRow(
                    title: l10n.hostMatchesSentBy(
                      score: contestScore(report.scores),
                      name: board.entry(report.entryId)?.name ?? '',
                    ),
                    titleMaxLines: 3,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
          CatchFieldLanes.divided(
            children: [
              for (final (index, side) in contest.sides.indexed)
                CatchField.input(
                  key: ValueKey<String>('host-matches-score-$index'),
                  copy: catchFieldCopy(l10n),
                  title: l10n.contestSide(board, side),
                  titleMaxLines: 3,
                  contractExemption:
                      'One of the two scores; the callable checks the pair.',
                  controller: _fields[index],
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  textInputAction: index == 0
                      ? TextInputAction.next
                      : TextInputAction.done,
                  errorText: index == contest.sides.length - 1
                      ? _problem
                      : null,
                ),
            ],
          ),
          _HostMatchesAbsentSection(board: board, contest: contest),
          if (send != null && send.refused)
            CatchButton(
              label: l10n.hostMatchesScoreForget,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => _pop(HostMatchesForgot(send)),
            )
          else if (!contest.status.isAhead)
            CatchButton(
              key: const ValueKey<String>('host-matches-reopen'),
              label: l10n.hostMatchesScoreReopen,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => _pop(const HostMatchesReopened()),
            ),
        ],
      ),
    );
  }

  void _confirm() {
    final l10n = context.l10n;
    final scores = [
      for (final field in _fields) ?int.tryParse(field.text.trim()),
    ];
    if (scores.length < 2) {
      setState(() => _problem = l10n.eventMatchesBothScores);
      return;
    }
    // Only a pool match can end level.
    if (scores.first == scores.last &&
        (widget.contest.stage != EventContestStage.pool ||
            !widget.board.decides(scores))) {
      setState(() => _problem = l10n.eventMatchesNeedsWinner);
      return;
    }
    _pop(HostMatchesScored(scores));
  }

  void _pop(HostMatchesDecision decision) =>
      Navigator.of(context).pop(decision);
}

/// A turn's marks, one row a judge. Judges give them, so the host can read
/// but never change one; it pops a [HostMatchesDecision].
class HostMatchesMarksSheet extends StatelessWidget {
  const HostMatchesMarksSheet({
    super.key,
    required this.board,
    required this.contest,
    required this.state,
  });

  final EventContestBoard board;
  final EventContest contest;
  final HostMatchesState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marks = state.marksOf(contest);
    final mark = state.markOf(contest);
    void pop(HostMatchesDecision decision) =>
        Navigator.of(context).pop(decision);
    return CatchSheet.standard(
      title: l10n.contestName(board, contest),
      subtitle: l10n.contestPart(board, contest),
      footer: contest.status == EventContestStatus.called
          ? CatchButton.sheet(
              role: CatchButtonEmphasis.commit,
              label: l10n.hostMatchesFinishTurn,
              onPressed: () => pop(const HostMatchesTurnEnded()),
            )
          : null,
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          if (board.isJudged)
            CatchSection(
              title: l10n.hostMatchesMarks(
                count: marks.length,
                mark: mark == null ? '' : contestScore([mark]),
              ),
              footer: board.revealed
                  ? null
                  : CatchText(
                      l10n.hostMatchesMarksPrivate,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
              children: [
                for (final (index, mark) in marks.indexed)
                  CatchIndexRow(
                    title: l10n.hostMatchesJudge(number: index + 1),
                    body: mark.note,
                    onTap: null,
                    end: CatchRowEnd.value(contestScore([mark.mark])),
                  ),
              ],
            ),
          if (!board.revealed) ...[
            _HostMatchesAbsentSection(board: board, contest: contest),
            CatchButton(
              key: const ValueKey<String>('host-matches-reopen'),
              label: l10n.hostMatchesScoreReopen,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => pop(const HostMatchesReopened()),
            ),
          ],
        ],
      ),
    );
  }
}

class _HostMatchesAbsentSection extends StatelessWidget {
  const _HostMatchesAbsentSection({required this.board, required this.contest});

  final EventContestBoard board;
  final EventContest contest;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostMatchesAbsent,
      children: [
        for (final entryId in contest.sideEntryIds)
          if (board.entry(entryId) case final entry? when !entry.withdrawn)
            CatchIndexRow(
              title: entry.name,
              titleMaxLines: 3,
              onTap: null,
              end: CatchRowEnd.action(
                label: l10n.eventMatchesNoShow,
                onPressed: () =>
                    Navigator.of(context).pop(HostMatchesNoShow(entry)),
              ),
            ),
      ],
    );
  }
}

/// Where and when one that has not begun is: another court, a later start,
/// or on now. Before the first turn the order can change too.
class HostMatchesPlanSheet extends StatefulWidget {
  const HostMatchesPlanSheet({
    super.key,
    required this.board,
    required this.contest,
    required this.now,
  });

  final EventContestBoard board;
  final EventContest contest;
  final DateTime now;

  @override
  State<HostMatchesPlanSheet> createState() => _HostMatchesPlanSheetState();
}

class _HostMatchesPlanSheetState extends State<HostMatchesPlanSheet> {
  late String? _court = widget.contest.resourceUnitId;
  DateTime? _startsAt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = widget.board;
    final contest = widget.contest;
    final moved = _court != contest.resourceUnitId || _startsAt != null;
    final last = board.contests.length - 1;
    return CatchSheet.standard(
      title: l10n.contestName(board, contest),
      subtitle: l10n.contestPart(board, contest),
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        label: moved ? l10n.hostMatchesSaveChanges : l10n.hostMatchesCallNow,
        onPressed: () => _pop(
          moved
              ? HostMatchesMoved(
                  resourceUnitId: _court == contest.resourceUnitId
                      ? null
                      : _court,
                  startsAt: _startsAt,
                )
              : HostMatchesCalled(resourceUnitId: _court),
        ),
      ),
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          if (board.resources.length > 1)
            CatchChoiceInput<String>.form(
              label: l10n.hostMatchesCourt,
              copy: catchFieldLabelTextCopy(l10n),
              values: [for (final court in board.resources) court.id],
              itemLabelBuilder: (id) =>
                  board.resources.firstWhere((court) => court.id == id).label,
              selected: {?_court},
              mode: CatchChipMode.single,
              onChanged: (chosen) => setState(() => _court = chosen.single),
            ),
          CatchFieldLanes.single(
            child: CatchField.nav(
              key: const ValueKey<String>('host-matches-not-before'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostMatchesNotBefore,
              valueText: AppTimeFormatters.time(
                _startsAt ?? contest.startsAt ?? board.startsAt,
              ),
              onTap: _pickTime,
            ),
          ),
          if (board.hasTurns && !board.hasBegun)
            CatchFieldLanes.divided(
              children: [
                if (contest.order > 0)
                  CatchField.action(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMatchesSooner,
                    onTap: () => _pop(const HostMatchesReordered(later: false)),
                  ),
                if (contest.order < last)
                  CatchField.action(
                    copy: catchFieldCopy(l10n),
                    title: l10n.hostMatchesLater,
                    onTap: () => _pop(const HostMatchesReordered(later: true)),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _pickTime() async {
    final from = _startsAt ?? widget.contest.startsAt ?? widget.board.startsAt;
    final picked = await showCatchTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(from),
      copy: catchTimePickerCopy(context.l10n),
      title: context.l10n.hostMatchesNotBefore,
    );
    if (picked == null || !mounted) return;
    // The nearest such time: an event can run past midnight.
    var at = DateTime(
      from.year,
      from.month,
      from.day,
      picked.hour,
      picked.minute,
    );
    if (at.difference(from).inHours > 12) {
      at = DateTime(at.year, at.month, at.day - 1, at.hour, at.minute);
    } else if (from.difference(at).inHours > 12) {
      at = DateTime(at.year, at.month, at.day + 1, at.hour, at.minute);
    }
    setState(() => _startsAt = at);
  }

  void _pop(HostMatchesDecision decision) =>
      Navigator.of(context).pop(decision);
}

/// How many courts there are; it pops the number.
class HostMatchesCourtsSheet extends StatefulWidget {
  const HostMatchesCourtsSheet({super.key});

  /// The most courts an event can have.
  static const int most = 100;

  @override
  State<HostMatchesCourtsSheet> createState() => _HostMatchesCourtsSheetState();
}

class _HostMatchesCourtsSheetState extends State<HostMatchesCourtsSheet> {
  var _courts = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      title: l10n.hostMatchesCourtsTitle,
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        label: l10n.hostMatchesCourtsSave,
        onPressed: () => Navigator.of(context).pop(_courts),
      ),
      child: CatchSection(
        children: [
          CatchIndexRow(
            title: l10n.hostMatchesCourts,
            onTap: null,
            end: CatchRowEnd.control(
              CatchStepper(
                value: _courts,
                min: 1,
                max: HostMatchesCourtsSheet.most,
                decreaseSemanticLabel: l10n.hostRunFewer(
                  setting: l10n.hostMatchesCourts,
                ),
                increaseSemanticLabel: l10n.hostRunMore(
                  setting: l10n.hostMatchesCourts,
                ),
                onChanged: (value) => setState(() => _courts = value.toInt()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
