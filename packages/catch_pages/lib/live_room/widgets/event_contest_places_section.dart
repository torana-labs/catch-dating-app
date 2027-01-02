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
  Widget build(BuildContext context) => CatchSection(
    title: context.l10n.eventMatchesFinalPlaces,
    children: [
      for (final place in board.finalPlaces)
        CatchFactRow(
          label: board.entry(place.entryId)?.name ?? '',
          rank: place.place,
          selected: mine.contains(place.entryId),
          value: switch (board.markOf(place.entryId)) {
            final mark? => contestScore([mark]),
            null => null,
          },
        ),
    ],
  );
}
