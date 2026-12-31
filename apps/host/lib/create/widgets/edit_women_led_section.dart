import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Whether women lead or host a saved event: as the organizer's page says,
/// or yes or no for this event alone. It stays open once guests have booked,
/// since it says who hosts and never who can come. After an admin turned the
/// label off it says so and offers no choice.
class EditWomenLedSection extends StatelessWidget {
  const EditWomenLedSection({
    super.key,
    required this.state,
    required this.onChanged,
  });

  final CreateFlowState state;

  /// Null follows the organizer's page.
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locked = editWomenLedLocked(state.organizer, state.edit!.event);
    final page = pageEditWomenLed(state.organizer) ? 'sameYes' : 'sameNo';
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchText(
          l10n.hostWomenLedTitle,
          variant: CatchTextVariant.labelAction,
        ),
        if (!locked)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              for (final (value, choice) in [
                (null, page),
                (true, 'yes'),
                (false, 'no'),
              ])
                CatchChip.choice(
                  key: ValueKey<String>('edit-women-led-${value ?? 'same'}'),
                  label: l10n.hostWomenLedChoice(choice: choice),
                  selected: state.draft.womenLed == value,
                  mode: CatchChipMode.single,
                  onPressed: state.canChange ? () => onChanged(value) : null,
                ),
            ],
          ),
        CatchText(
          locked ? l10n.hostWomenLedLocked : l10n.hostWomenLedEventNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}
