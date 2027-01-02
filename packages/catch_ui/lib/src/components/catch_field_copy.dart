import 'package:catch_ui/src/components/catch_field_label_text.dart';
import 'package:catch_ui/src/components/catch_form_validation_copy.dart';

/// What every field says itself: what is wrong, what it clears and how its save
/// goes.
class CatchFieldCopy {
  const CatchFieldCopy({
    required this.label,
    required this.validation,
    required this.doneLabel,
    required this.savingSemanticLabel,
    required this.savedSemanticLabel,
    required this.clearTooltip,
  });

  final CatchFieldLabelTextCopy label;
  final CatchFormValidationCopy validation;

  /// Closes a list that takes several choices.
  final String doneLabel;
  final String savingSemanticLabel;
  final String savedSemanticLabel;
  final String Function(String? title) clearTooltip;
}
