import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventAssistanceMovementGroup = ({String id, String label});

/// Capability-specific entry to the same group controls in both runtimes.
class EventAssistanceMovementSection extends StatefulWidget {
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
  State<EventAssistanceMovementSection> createState() =>
      _EventAssistanceMovementSectionState();
}

class _EventAssistanceMovementSectionState
    extends State<EventAssistanceMovementSection> {
  String? _group;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selected = widget.groups.length == 1
        ? widget.groups.single
        : widget.groups.where((g) => g.id == _group).firstOrNull;
    return CatchSection(
      title: l10n.eventAssistanceMovementTitle,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          children: [
            CatchText(
              l10n.eventAssistanceMovementBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (widget.groups.length > 1)
              CatchFieldLanes.single(
                child: CatchField<String>.select(
                  copy: catchFieldCopy(l10n),
                  title: l10n.eventAssistanceMovementGroup,
                  contractExemption:
                      'Navigation to a configured group; the opened departure review authorizes every action.',
                  values: widget.groups.map((g) => g.id).toList(),
                  value: selected?.id,
                  itemLabelBuilder: (id) =>
                      widget.groups.firstWhere((g) => g.id == id).label,
                  onChanged: (id) => setState(() => _group = id),
                ),
              ),
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchButton(
                  label: l10n.eventAssistanceDepartureTitle,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: selected == null
                      ? null
                      : () => widget.onDeparture(selected.id),
                ),
                if (widget.onCheckpointHistory != null)
                  CatchButton(
                    label: l10n.eventAssistanceHistoryTitle,
                    variant: CatchButtonVariant.quiet,
                    fullWidth: true,
                    onPressed: selected == null
                        ? null
                        : () => widget.onCheckpointHistory!(selected.id),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
