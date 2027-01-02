import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Where and when one that has not begun is: another court, a later start,
/// or on now. Before the first turn the order can change too.
class HostMatchesPlanSheet extends StatefulWidget {
  const HostMatchesPlanSheet({
    super.key,
    required this.board,
    required this.contest,
  });

  final EventContestBoard board;
  final EventContest contest;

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
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            if (board.resources.length > 1)
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-matches-court'),
                label: l10n.hostMatchesCourt,
                value: _court,
                options: [
                  for (final court in board.resources)
                    CatchSelectionMenuItem(value: court.id, label: court.label),
                ],
                onChanged: (court) => setState(() => _court = court),
              ),
            CatchTimeField(
              key: const ValueKey<String>('host-matches-not-before'),
              label: l10n.hostMatchesNotBefore,
              value: TimeOfDay.fromDateTime(_from),
              onChanged: (time) {
                if (time != null) setState(() => _startsAt = _nearest(time));
              },
            ),
          ],
        ),
        if (board.hasTurns && !board.hasBegun)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              if (contest.order > 0)
                CatchButton(
                  label: l10n.hostMatchesSooner,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () =>
                      _pop(const HostMatchesReordered(later: false)),
                ),
              if (contest.order < last)
                CatchButton(
                  label: l10n.hostMatchesLater,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () =>
                      _pop(const HostMatchesReordered(later: true)),
                ),
            ],
          ),
      ],
      title: contestName(l10n, board, contest),
      subtitle: contestPart(l10n, board, contest),
      primary: CatchDockAction(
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
    );
  }

  DateTime get _from =>
      _startsAt ?? widget.contest.startsAt ?? widget.board.startsAt;

  /// The nearest such [time] on the clock [_from] is on, which is the event's:
  /// an event can run past midnight.
  DateTime _nearest(TimeOfDay time) {
    final from = _from;
    final minutes =
        (time.hour - from.hour) * Duration.minutesPerHour +
        time.minute -
        from.minute;
    const halfDay = Duration.minutesPerDay ~/ 2;
    return from.add(
      Duration(
        minutes: minutes > halfDay
            ? minutes - Duration.minutesPerDay
            : minutes < -halfDay
            ? minutes + Duration.minutesPerDay
            : minutes,
        seconds: -from.second,
        milliseconds: -from.millisecond,
      ),
    );
  }

  void _pop(HostMatchesDecision decision) =>
      Navigator.of(context).pop(decision);
}
