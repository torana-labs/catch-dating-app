import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventAssistanceMovementGroup = ({String id, String label});

/// What a host opens to record a group on the move, live and in practice. With
/// more than one group each row says whose it is.
class EventAssistanceMovementSection extends StatelessWidget {
  const EventAssistanceMovementSection({
    super.key,
    required this.groups,
    required this.onDeparture,
    this.onCheckpointHistory,
  });

  final List<EventAssistanceMovementGroup> groups;
  final ValueChanged<String> onDeparture;
  final ValueChanged<String>? onCheckpointHistory;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final several = groups.length > 1;
    return CatchSection(
      title: l10n.eventAssistanceMovementTitle,
      footer: CatchText(
        l10n.eventAssistanceMovementBody,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      children: [
        for (final group in groups)
          CatchLinkRow(
            key: ValueKey('movement.departure.${group.id}'),
            title: l10n.eventAssistanceDepartureTitle,
            value: several ? group.label : null,
            onTap: () => onDeparture(group.id),
          ),
        if (onCheckpointHistory case final open?)
          for (final group in groups)
            CatchLinkRow(
              key: ValueKey('movement.history.${group.id}'),
              title: l10n.eventAssistanceHistoryTitle,
              value: several ? group.label : null,
              onTap: () => open(group.id),
            ),
      ],
    );
  }
}
