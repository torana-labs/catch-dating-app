import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef EventAssistanceDepartureHistoryItem = ({
  int revision,
  int confirmedAt,
  String? title,
  int rosterSize,
  int reportRevision,
  int accountedForCount,
  bool hasCheckpoint,
});

/// The trips a group made: a trip with a check at its end opens who arrived.
class EventAssistanceDepartureHistorySection extends StatelessWidget {
  const EventAssistanceDepartureHistorySection({
    super.key,
    required this.items,
    required this.onCheckpoint,
    this.onEarlier,
    this.onNewer,
  });
  final List<EventAssistanceDepartureHistoryItem> items;
  final ValueChanged<int> onCheckpoint;
  final VoidCallback? onEarlier, onNewer;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      empty: l10n.eventAssistanceHistoryEmpty,
      footer: onNewer == null && onEarlier == null
          ? null
          : EventAssistancePagerSection(
              previousLabel: l10n.eventAssistanceHistoryNewer,
              nextLabel: l10n.eventAssistanceHistoryEarlier,
              onPrevious: onNewer,
              onNext: onEarlier,
            ),
      children: [
        for (final row in items)
          if (row.hasCheckpoint)
            CatchLinkRow(
              key: ValueKey('checkpoint.history.${row.revision}'),
              title: row.title ?? l10n.eventAssistanceHistoryEarlierSetup,
              support: _about(l10n, row),
              onTap: () => onCheckpoint(row.revision),
            )
          else
            CatchFactRow(
              key: ValueKey('checkpoint.history.${row.revision}'),
              label: row.title ?? l10n.eventAssistanceHistoryEarlierSetup,
              value: _about(l10n, row),
            ),
      ],
    );
  }

  String _about(
    AppLocalizations l10n,
    EventAssistanceDepartureHistoryItem row,
  ) {
    final left = DateTime.fromMillisecondsSinceEpoch(row.confirmedAt);
    return [
      l10n.eventAssistanceHistoryDepartureAt(
        number: row.revision,
        date: AppTimeFormatters.weekdayDayMonth(left),
        time: AppTimeFormatters.time(left),
      ),
      l10n.eventAssistanceHistoryRosterSize(count: row.rosterSize),
      if (!row.hasCheckpoint)
        l10n.eventAssistanceHistoryNoCheckpoint
      else if (row.reportRevision == 0)
        l10n.eventAssistanceHistoryNoReport
      else
        l10n.eventAssistanceHistoryObserved(
          count: row.accountedForCount,
          total: row.rosterSize,
        ),
    ].join('\n');
  }
}
