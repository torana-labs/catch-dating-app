import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class HostMatchesAbsentSection extends StatelessWidget {
  const HostMatchesAbsentSection({
    super.key,
    required this.board,
    required this.contest,
  });

  final EventContestBoard board;
  final EventContest contest;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final playing = [
      for (final entryId in contest.sideEntryIds)
        if (board.entry(entryId) case final entry? when !entry.withdrawn) entry,
    ];
    return switch (CatchFilled.of(playing)) {
      final playing? => CatchSection(
        title: l10n.hostMatchesAbsent,
        children: [
          for (final entry in playing)
            CatchIndexRow(
              key: ValueKey<String>('host-matches-absent-${entry.entryId}'),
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
      ),
      // Everyone in it already left, so there is nobody to mark.
      null => const SizedBox.shrink(),
    };
  }
}
