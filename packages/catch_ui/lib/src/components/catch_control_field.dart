import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_box_layout.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:flutter/widgets.dart';

/// A field around a control with a shape of its own, such as a strip of days, a
/// row of choices or a set of photos: the label over it and the help or error
/// under it stand where a text field has them, so all fields of a form line up.
///
/// A value picked elsewhere is a `CatchPickerField`, which looks like a text
/// field. A screen reader hears the label before what the control holds.
class CatchControlField extends StatelessWidget with CatchOutlinedField {
  const CatchControlField({
    super.key,
    required this.label,
    required this.child,
    this.help,
    this.error,
    this.optional = false,
  });

  final String label;
  final Widget child;
  final String? help;
  final String? error;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final copy = CatchCopyScope.of(context).field.label;
    final error = this.error?.trim() ?? '';
    final mode = CatchFormScope.labelModeOf(
      context,
      field: null,
      optional: optional,
      // Only the control knows, and an error says what is missing anyway.
      empty: false,
      error: error.isEmpty ? null : error,
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: mode.isOptional ? copy.optionalSemantics(label) : label,
      child: Padding(
        // The room every field keeps above and below itself.
        padding: const EdgeInsets.symmetric(
          vertical: CatchFieldTokens.boxRowVerticalPadding,
        ),
        child: CatchFieldBoxLayout.open(
          copy: copy,
          label: label,
          labelMode: mode,
          supportText: error.isEmpty ? help : error,
          states: {if (error.isNotEmpty) WidgetState.error},
          child: child,
        ),
      ),
    );
  }
}
