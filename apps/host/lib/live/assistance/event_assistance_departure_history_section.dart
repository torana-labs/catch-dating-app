import 'package:catch_l10n/l10n.dart';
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

/// Saved records use readable record rows, with disclosure only for report detail.
class EventAssistanceDepartureHistorySection extends StatelessWidget {
  const EventAssistanceDepartureHistorySection({
    super.key,
    required this.items,
    required this.contextMessage,
    required this.onCheckpoint,
    required this.onReload,
    this.onEarlier,
    this.onNewer,
  });
  final List<EventAssistanceDepartureHistoryItem> items;
  final String contextMessage;
  final ValueChanged<int> onCheckpoint;
  final VoidCallback onReload;
  final VoidCallback? onEarlier, onNewer;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final local = MaterialLocalizations.of(context);
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              contextMessage,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            CatchText(
              l10n.eventAssistanceHistoryBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        CatchSection(
          whenEmpty: CatchEmptyReason.fillsItself(
            title: l10n.emptyDeparturesTitle,
          ),
          children: [
            for (final row in items)
              CatchIndexRow(
                key: ValueKey('checkpoint.history.${row.revision}'),
                icon: CatchIcons.people,
                title: row.title ?? l10n.eventAssistanceHistoryEarlierSetup,
                subtitle: l10n.eventAssistanceHistoryRosterSize(
                  count: row.rosterSize,
                ),
                body: row.hasCheckpoint
                    ? row.reportRevision == 0
                          ? l10n.eventAssistanceHistoryNoReport
                          : l10n.eventAssistanceHistoryObserved(
                              count: row.accountedForCount,
                              total: row.rosterSize,
                            )
                    : l10n.eventAssistanceHistoryNoCheckpoint,
                meta: l10n.eventAssistanceHistoryDepartureAt(
                  number: row.revision,
                  date: local.formatMediumDate(
                    DateTime.fromMillisecondsSinceEpoch(row.confirmedAt),
                  ),
                  time: local.formatTimeOfDay(
                    TimeOfDay.fromDateTime(
                      DateTime.fromMillisecondsSinceEpoch(row.confirmedAt),
                    ),
                  ),
                ),
                end: row.hasCheckpoint
                    ? const CatchRowEnd.opens()
                    : const CatchRowEnd.none(),
                onTap: row.hasCheckpoint
                    ? () => onCheckpoint(row.revision)
                    : null,
              ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
            if (onNewer != null)
              CatchButton(
                label: l10n.eventAssistanceHistoryNewer,
                variant: CatchButtonVariant.secondary,
                onPressed: onNewer,
              ),
            if (onEarlier != null)
              CatchButton(
                label: l10n.eventAssistanceHistoryEarlier,
                variant: CatchButtonVariant.secondary,
                onPressed: onEarlier,
              ),
            CatchButton(
              label: l10n.eventAssistanceHistoryReload,
              variant: CatchButtonVariant.quiet,
              onPressed: onReload,
            ),
          ],
        ),
      ],
    );
  }
}
