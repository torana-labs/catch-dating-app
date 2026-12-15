import 'package:catch_dating_app/contexts/formats/domain/event_success_activity_profile.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_standings.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The standings unlocked together: one ranked row per team or table, as
/// the scores board lists them.
class EventSuccessStandingsSection extends StatelessWidget {
  const EventSuccessStandingsSection({
    super.key,
    required this.entries,
    required this.unitOutcome,
  });

  final List<EventSuccessStandingEntry> entries;
  final EventSuccessUnitOutcome unitOutcome;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title:
          l10n.eventSuccessEventSuccessLiveRevealWidgetsTitleUnlockedTogether,
      children: [
        for (final entry in entries)
          CatchIndexRow(
            title: entry.unitLabel,
            rank: entry.position,
            value: unitOutcome == EventSuccessUnitOutcome.score
                ? l10n.eventSuccessLiveControlPointsValue(points: entry.value)
                : l10n.eventSuccessLiveControlRankValue(
                    rank: entry.value.toInt(),
                  ),
            density: CatchIndexRowSize.compact,
            onTap: null,
          ),
      ],
    );
  }
}
