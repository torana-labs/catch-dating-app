import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The scoreboard: each team or player's place, and what they have in all
/// unless places are what is recorded.
class LiveStandingsTable extends StatelessWidget {
  const LiveStandingsTable({
    super.key,
    required this.entries,
    required this.total,
  });

  /// First place first.
  final List<EventSuccessStandingEntry> entries;

  /// Shows what each has in all.
  final bool total;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    return CatchTable(
      label: l10n.hostMatchesStandings,
      columns: [
        CatchTableColumn(
          label: l10n.eventMatchesColumnName,
          flex: 4,
          variant: CatchTableColumnVariant.title,
        ),
        if (total)
          CatchTableColumn(
            label: l10n.hostLiveTableTotal,
            flex: 3,
            variant: CatchTableColumnVariant.number,
          ),
      ],
      children: [
        for (final entry in entries)
          CatchTableRow.cells(
            key: ValueKey<String>('live-standings-${entry.unitId}'),
            cells: [
              CatchTableCell.title(
                l10n.eventMatchesPlaced(
                  place: entry.position,
                  name: entry.unitLabel,
                ),
              ),
              if (total)
                CatchTableCell.number(
                  entry.value,
                  text: numbers.format(entry.value),
                ),
            ],
          ),
      ],
    );
  }
}
