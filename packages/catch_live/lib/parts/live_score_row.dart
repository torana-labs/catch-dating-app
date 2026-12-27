import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// One team on the scoreboard: its place, its name and its running total. A
/// night of finishing places has no total, since the place is the result.
class LiveScoreRow extends StatelessWidget {
  const LiveScoreRow({super.key, required this.entry, this.total = true});

  final EventSuccessStandingEntry entry;
  final bool total;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: entry.unitLabel,
    onTap: null,
    density: CatchIndexRowSize.compact,
    rank: entry.position,
    end: total
        ? CatchRowEnd.value(
            NumberFormat.decimalPattern(
              Localizations.localeOf(context).toLanguageTag(),
            ).format(entry.value),
          )
        : const CatchRowEnd.none(),
  );
}
