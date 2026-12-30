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
    return CatchSection(
      title: l10n.contestPool(index),
      note: progression.kind == EventProgressionKind.poolsThenKnockout
          ? l10n.eventMatchesAdvance(count: progression.advancePerPool)
          : null,
      children: [
        for (final row in board.pools[index])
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

/// The final places, best first, with the mark each turn got.
class EventContestPlacesSection extends StatelessWidget {
  const EventContestPlacesSection({
    super.key,
    required this.board,
    this.mine = const {},
  });

  final EventContestBoard board;
  final Set<String> mine;

  @override
  Widget build(BuildContext context) => CatchSection(
    title: context.l10n.eventMatchesFinalPlaces,
    children: [
      for (final place in board.finalPlaces)
        CatchIndexRow(
          title: board.entry(place.entryId)?.name ?? '',
          titleMaxLines: 3,
          rank: place.place,
          density: CatchIndexRowSize.compact,
          selected: mine.contains(place.entryId),
          onTap: null,
          end: switch (board.markOf(place.entryId)) {
            final mark? => CatchRowEnd.value(contestScore([mark])),
            null => const CatchRowEnd.none(),
          },
        ),
    ],
  );
}
