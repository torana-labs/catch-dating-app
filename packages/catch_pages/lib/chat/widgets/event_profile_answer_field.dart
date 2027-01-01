import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// An entire reviewed answer, never an ellipsized summary of what will be shared.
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
  Widget build(BuildContext context) => switch (selected) {
    null => CatchFactRow(label: label, value: answer),
    final selected => CatchSettingRow(
      title: label,
      support: answer,
      value: selected,
      onChanged: onChanged,
      contractExemption:
          'Only explicitly selected eligible fields at the reviewed account, profile and organizer card revisions can be shared.',
    ),
  };
}
