import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_field_label_layout.dart';
import 'package:catch_ui/src/components/catch_field_label_text_mode.dart';
import 'package:catch_ui/src/components/catch_field_label_text_size.dart';
import 'package:catch_ui/src/components/catch_field_text_lines.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// Already-localized optional-field copy supplied by the caller.
class CatchFieldLabelTextCopy {
  const CatchFieldLabelTextCopy({
    required this.optionalLabel,
    required this.optionalSuffix,
    required this.optionalSemantics,
  });

  final String optionalLabel;
  final String optionalSuffix;
  final String Function(String label) optionalSemantics;
}

/// Field-owned visible label and localized optional accessibility description.
class CatchFieldLabelText extends StatelessWidget {
  const CatchFieldLabelText({
    super.key,
    required this.label,
    required this.copy,
    this.mode = CatchFieldLabelTextMode.visible,
    this.hasError = false,
    this.size = CatchFieldLabelTextSize.sm,
  }) : inlineOptional = false,
       style = null,
       maxLines = 1;

  const CatchFieldLabelText.inline({
    super.key,
    required this.label,
    required this.copy,
    required this.style,
    this.mode = CatchFieldLabelTextMode.visible,
    this.hasError = false,
    this.maxLines = 1,
  }) : inlineOptional = true,
       size = CatchFieldLabelTextSize.sm;

  final String label;
  final CatchFieldLabelTextCopy copy;
  final CatchFieldLabelTextMode mode;
  final bool hasError;
  final CatchFieldLabelTextSize size;
  final bool inlineOptional;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final isOptional = mode.isOptional && CatchFormScope.saysOptional(context);
    if (!mode.showsLabel) {
      return Semantics(
        label: isOptional ? copy.optionalSemantics(label) : label,
        child: const SizedBox.shrink(),
      );
    }
    final t = CatchTokens.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final showOptionalBadge = isOptional && !largeText;
    final labelStyle = size == CatchFieldLabelTextSize.lg
        ? CatchTextStyles.titleS(context, color: hasError ? t.danger : t.ink2)
        // `label-action`: 14 / 600, sentence case.
        : CatchTextStyles.fieldLabel(
            context,
            color: hasError ? t.danger : null,
          );

    if (inlineOptional) {
      final effectiveStyle = style ?? labelStyle;
      final lines = catchFieldTextLines(context, maxLines);
      final suffixLines = catchFieldTextLines(context, 1);
      final labelText = Text(
        label,
        style: effectiveStyle,
        maxLines: lines.maxLines,
        overflow: lines.overflow,
      );
      if (!isOptional) return labelText;

      // Keep the visible label as its own text node so clients can target the
      // field name without folding the optional qualifier into that name.
      // Regular weight, so the suffix recedes beside the label.
      final suffixStyle = effectiveStyle.copyWith(
        color: hasError ? t.danger : t.ink3,
        fontWeight: FontWeight.w400,
      );
      final suffixText = Text(
        // Large text nearly always puts the word on a line of its own.
        largeText ? copy.optionalLabel : copy.optionalSuffix,
        style: suffixStyle,
        maxLines: suffixLines.maxLines,
        overflow: suffixLines.overflow,
      );
      // The qualifier drops under the name when the two do not fit side by
      // side, so neither is cut.
      return Semantics(
        label: copy.optionalSemantics(label),
        excludeSemantics: true,
        child: largeText
            ? Wrap(spacing: CatchSpacing.s3, children: [labelText, suffixText])
            : CatchFieldLabelLayout(
                label: labelText,
                suffix: suffixText,
                separatorWidth: _separatorWidth(context, suffixStyle),
              ),
      );
    }

    return Semantics(
      label: isOptional ? copy.optionalSemantics(label) : label,
      excludeSemantics: true,
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              overflow: largeText ? null : TextOverflow.ellipsis,
              style: labelStyle,
            ),
          ),
          if (showOptionalBadge) ...[
            const SizedBox(width: CatchSpacing.s2),
            CatchBadge.optional(label: copy.optionalLabel, hasError: hasError),
          ],
        ],
      ),
    );
  }

  /// What [copy]'s suffix holds before the word itself: " · ".
  double _separatorWidth(BuildContext context, TextStyle style) {
    final word = copy.optionalSuffix.indexOf(copy.optionalLabel);
    if (word <= 0) return 0;
    final separator = TextPainter(
      text: TextSpan(
        text: copy.optionalSuffix.substring(0, word),
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = separator.width;
    separator.dispose();
    return width;
  }
}
