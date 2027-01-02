import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// Edits an ordered numeric interval through two independently movable ends.
///
/// Owns contract-derived bounds, native range semantics and Catch track styling.
/// Callers own draft updates and end-of-drag persistence; the surrounding Field
/// owns labels, validation and save orchestration.
class CatchRangeInput extends StatelessWidget {
  const CatchRangeInput({
    super.key,
    required this.values,
    required this.onChanged,
    this.minimumContract,
    this.maximumContract,
    this.onChangeEnd,
    this.min,
    this.max,
    this.divisions,
    this.minLabel,
    this.maxLabel,
    this.semanticValueBuilder,
  });

  final RangeValues values;
  final ValueChanged<RangeValues>? onChanged;
  final ValueChanged<RangeValues>? onChangeEnd;
  final CatchContractFieldConstraints? minimumContract;
  final CatchContractFieldConstraints? maximumContract;
  final double? min;
  final double? max;
  final int? divisions;
  final String? minLabel;
  final String? maxLabel;
  final SemanticFormatterCallback? semanticValueBuilder;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final onChanged = this.onChanged;
    final effectiveMin = min ?? minimumContract?.minimum?.toDouble() ?? 0;
    final effectiveMax = max ?? maximumContract?.maximum?.toDouble() ?? 100;
    assert(
      effectiveMin >= (minimumContract?.minimum ?? effectiveMin) &&
          effectiveMax <= (maximumContract?.maximum ?? effectiveMax),
      'A range cannot reach past what its contract takes.',
    );
    final contractStep =
        minimumContract?.multipleOf ?? maximumContract?.multipleOf;
    final effectiveDivisions =
        divisions ??
        (contractStep == null
            ? null
            : ((effectiveMax - effectiveMin) / contractStep).round());
    assert(
      values.start >= effectiveMin && values.end <= effectiveMax,
      'CatchRangeInput values must stay inside contract-derived bounds.',
    );
    final slider = SliderTheme(
      // A 4 px line2 track with an ink fill, and a 24 px surface thumb lifted
      // off it.
      data: SliderTheme.of(context).copyWith(
        trackHeight: CatchSpacing.s1,
        activeTrackColor: t.primary,
        inactiveTrackColor: t.line2,
        thumbColor: t.surface,
        rangeThumbShape: const RoundRangeSliderThumbShape(
          enabledThumbRadius: CatchSpacing.s3,
          elevation: CatchElevation.physicalControl,
        ),
        overlayColor: t.primary.withValues(
          alpha: CatchOpacity.controlOverlayPressed,
        ),
        // The slider takes its hit height from its largest part, so the
        // overlay and not a box around it makes the target big enough.
        overlayShape: RoundSliderOverlayShape(
          overlayRadius: CatchPlatformTokens.minimumInteractiveExtent / 2,
        ),
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        disabledActiveTickMarkColor: Colors.transparent,
        disabledInactiveTickMarkColor: Colors.transparent,
      ),
      child: RangeSlider(
        min: effectiveMin,
        max: effectiveMax,
        divisions: effectiveDivisions,
        values: values,
        semanticFormatterCallback: semanticValueBuilder,
        onChanged: onChanged == null
            ? null
            : (next) {
                // A smooth slider has no steps to feel.
                if (effectiveDivisions != null && next != values) {
                  catchSelectionHaptic();
                }
                onChanged(next);
              },
        onChangeEnd: onChangeEnd,
      ),
    );

    if (minLabel == null && maxLabel == null) return slider;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        slider,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                minLabel ?? '',
                style: CatchTextStyles.supporting(context, color: t.ink3),
              ),
              Text(
                maxLabel ?? '',
                style: CatchTextStyles.supporting(context, color: t.ink3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
