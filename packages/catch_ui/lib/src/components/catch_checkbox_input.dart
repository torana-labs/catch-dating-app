import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// One acknowledgement or checklist value, with checked semantics.
/// Settings use CatchToggleInput; multiple choices use CatchChoiceInput.
class CatchCheckboxInput extends StatelessWidget {
  const CatchCheckboxInput({
    super.key,
    required this.value,
    required this.onChanged,
    required String this.label,
    this.description,
    this.semanticLabel,
  }) : enabled = onChanged != null;

  /// The box alone, for a row that takes the tap itself.
  const CatchCheckboxInput.mark({
    super.key,
    required this.value,
    required this.enabled,
  }) : onChanged = null,
       label = null,
       description = null,
       semanticLabel = null;

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  /// Null draws the box alone.
  final String? label;
  final String? description;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final onChanged = this.onChanged;
    final label = this.label;
    return Opacity(
      opacity: enabled ? CatchOpacity.visible : CatchOpacity.disabledControl,
      child: Material(
        color: Colors.transparent,
        child: label == null
            // Only the drawn box: no press, no focus and nothing to read.
            ? IgnorePointer(
                child: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: Checkbox.width,
                      child: OverflowBox(
                        maxWidth: double.infinity,
                        maxHeight: double.infinity,
                        child: Checkbox(
                          value: value,
                          activeColor: t.primary,
                          checkColor: t.primaryInk,
                          onChanged: enabled ? (_) {} : null,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : CheckboxListTile(
                value: value,
                activeColor: t.primary,
                checkColor: t.primaryInk,
                onChanged: onChanged == null
                    ? null
                    : (next) => onChanged(next!),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                // The corners of the press.
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CatchRadius.sm),
                ),
                checkboxSemanticLabel: semanticLabel,
                title: ExcludeSemantics(
                  excluding: semanticLabel != null,
                  child: CatchText(
                    label,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.primary,
                  ),
                ),
                subtitle: description == null
                    ? null
                    : Text(description!, style: CatchTextStyles.bodyS(context)),
              ),
      ),
    );
  }
}
