import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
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
    return CatchSheet.standard(
      title: contestName(l10n, board, contest),
      subtitle: contestPart(l10n, board, contest),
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
              contractExemption:
                  'Lists the courts this board already has; the server checks the one sent.',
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
