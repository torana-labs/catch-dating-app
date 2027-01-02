import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// One acknowledgement or checklist value, with checked semantics.
/// Settings use CatchToggleInput; multiple choices use CatchChoiceInput.
class CatchCheckboxInput extends StatefulWidget implements CatchRowControl {
  const CatchCheckboxInput({
    super.key,
    required this.value,
    required this.onChanged,
    required String this.label,
    this.description,
  }) : enabled = onChanged != null;

  /// The box alone, for a row that takes the tap itself.
  const CatchCheckboxInput.mark({
    super.key,
    required this.value,
    required this.enabled,
  }) : onChanged = null,
       label = null,
       description = null;

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  /// Null draws the box alone.
  final String? label;
  final String? description;

  @override
  State<CatchCheckboxInput> createState() => _CatchCheckboxInputState();
}

class _CatchCheckboxInputState extends State<CatchCheckboxInput>
    with CatchSelectionTick {
  @override
  bool chosenIn(CatchCheckboxInput widget) => widget.value;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final CatchCheckboxInput(:value, :onChanged, :enabled, :label) = widget;
    final description = widget.description;
    final inBox = CatchBoxScope.of(context);
    final toggle = ticking(onChanged == null ? null : () => onChanged(!value));
    // Its own color for a ticked box that can't be changed too.
    final fill = WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? t.primary : null,
    );
    final control = Opacity(
      opacity: enabled || value
          ? CatchOpacity.visible
          : CatchOpacity.disabledControl,
      child: Material(
        color: Colors.transparent,
        child: label == null
            ? SizedBox.square(
                dimension: Checkbox.width,
                child: OverflowBox(
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Checkbox(
                    value: value,
                    fillColor: fill,
                    checkColor: t.primaryInk,
                    onChanged: enabled ? (_) {} : null,
                  ),
                ),
              )
            : CheckboxListTile(
                value: value,
                fillColor: fill,
                checkColor: t.primaryInk,
                onChanged: toggle == null ? null : (_) => toggle(),
                controlAffinity: ListTileControlAffinity.leading,
                // In a section's box it brings a row's own room, which takes
                // the tap too, so the box adds none.
                contentPadding: inBox
                    ? const EdgeInsets.symmetric(vertical: CatchSpacing.s4)
                    : EdgeInsets.zero,
                minVerticalPadding: inBox ? 0 : null,
                minTileHeight: inBox ? 0 : null,
                // The corners of the press.
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CatchRadius.sm),
                ),
                title: CatchRowTextLayout(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CatchText(
                        label,
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.primary,
                      ),
                      if (description != null)
                        Text(
                          description,
                          style: CatchTextStyles.bodyS(context),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
    if (label != null) return control;
    // Only the drawn box: no press, no focus and nothing to read. The press
    // has to pass the Material too, or the row never hears it.
    return IgnorePointer(
      child: ExcludeFocus(child: ExcludeSemantics(child: control)),
    );
  }
}
