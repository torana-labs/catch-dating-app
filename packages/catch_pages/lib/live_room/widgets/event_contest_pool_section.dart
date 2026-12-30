import 'package:catch_formats/formats.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One pool's table, best first. [mine] marks the guest's own lines.
class EventContestPoolSection extends StatelessWidget {
  const EventContestPoolSection({
    super.key,
    required this.board,
    required this.index,
    this.mine = const {},
  });

  final EventContestBoard board;
  final int index;
  final Set<String> mine;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final progression = board.progression;
    final rows = CatchFilled.of(board.pools[index]);
    if (rows == null) return const SizedBox.shrink();
    return CatchSection(
      title: contestPool(l10n, index),
      note: progression.kind == EventProgressionKind.poolsThenKnockout
          ? l10n.eventMatchesAdvance(count: progression.advancePerPool)
          : null,
      children: [
        for (final row in rows)
          CatchIndexRow(
            title: board.entry(row.entryId)?.name ?? '',
            titleMaxLines: 3,
            body: l10n.eventMatchesRecord(played: row.played, won: row.won),
            rank: row.place,
            density: CatchIndexRowSize.compact,
            selected: mine.contains(row.entryId),
            onTap: null,
            end: CatchRowEnd.value(l10n.eventMatchesPoints(points: row.points)),
          ),
      ],
    );
  }
}
