import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// An entire reviewed answer, never an ellipsized summary of what will be shared.
/// The optional toggle uses the same interaction and tokens as CatchField.
class EventProfileAnswerField extends StatelessWidget {
  const EventProfileAnswerField.read({
    super.key,
    required this.label,
    required this.answer,
  }) : selected = null,
       onChanged = null;

  const EventProfileAnswerField.share({
    super.key,
    required this.label,
    required this.answer,
    required bool this.selected,
    required this.onChanged,
  });

  final String label, answer;
  final bool? selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      vertical: CatchLayout.fieldRowVerticalPadding,
    ),
    child: CatchStack(
      gap: CatchStackGap.g4,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          align: CatchStackAlign.center,
          gap: CatchStackGap.g16,
          children: [
            Expanded(
              child: CatchText(
                label,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
            ),
            if (selected case final value?)
              CatchToggleInput.field(
                value: value,
                onChanged: onChanged,
                semanticLabel: label,
                contractExemption:
                    'Only explicitly selected eligible fields at the reviewed account, profile and organizer card revisions can be shared.',
              ),
          ],
        ),
        CatchText(answer),
      ],
    ),
  );
}
