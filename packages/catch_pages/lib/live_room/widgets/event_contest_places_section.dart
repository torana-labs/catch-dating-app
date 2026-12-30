import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
  Widget build(BuildContext context) {
    final places = CatchFilled.of(board.finalPlaces);
    if (places == null) return const SizedBox.shrink();
    return CatchSection(
      title: context.l10n.eventMatchesFinalPlaces,
      children: [
        for (final place in places)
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
}
