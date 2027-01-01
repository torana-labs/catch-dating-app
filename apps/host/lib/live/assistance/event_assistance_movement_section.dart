import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventAssistanceMovementGroup = ({String id, String label});

/// What a host opens to record a group on the move, live and in practice. With
/// more than one group each has a section of its own.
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
    final title = l10n.eventAssistanceMovementTitle;
    final several = groups.length > 1;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        for (final group in groups)
          CatchSection(
            kicker: several ? title : null,
            title: several ? group.label : title,
            footer: group != groups.last
                ? null
                : CatchText(
                    l10n.eventAssistanceMovementBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              CatchLinkRow(
                key: ValueKey('movement.departure.${group.id}'),
                title: l10n.eventAssistanceDepartureTitle,
                onTap: () => onDeparture(group.id),
              ),
              if (onCheckpointHistory case final open?)
                CatchLinkRow(
                  key: ValueKey('movement.history.${group.id}'),
                  title: l10n.eventAssistanceHistoryTitle,
                  onTap: () => open(group.id),
                ),
            ],
          ),
      ],
    );
  }
}
