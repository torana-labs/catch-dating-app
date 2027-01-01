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
    final title = contestPool(l10n, index);
    return CatchSection(
      title: title,
      note: progression.kind == EventProgressionKind.poolsThenKnockout
          ? l10n.eventMatchesAdvance(count: progression.advancePerPool)
          : null,
      children: [
        CatchTable(
          label: title,
          columns: [
            CatchTableColumn(
              label: l10n.eventMatchesColumnName,
              variant: CatchTableColumnVariant.title,
            ),
            for (final label in [
              l10n.eventMatchesColumnPlayed,
              l10n.eventMatchesColumnWon,
              l10n.eventMatchesColumnPoints,
            ])
              CatchTableColumn(
                label: label,
                width: CatchSpacing.s12,
                variant: CatchTableColumnVariant.number,
              ),
          ],
          children: [
            for (final row in board.pools[index])
              CatchTableRow.cells(
                cells: [
                  CatchTableCell.title(
                    l10n.eventMatchesPlaced(
                      place: row.place,
                      name: board.entry(row.entryId)?.name ?? '',
                    ),
                    subtitle: mine.contains(row.entryId)
                        ? l10n.eventMatchesYou
                        : null,
                  ),
                  CatchTableCell.number(row.played),
                  CatchTableCell.number(row.won),
                  CatchTableCell.number(row.points),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
