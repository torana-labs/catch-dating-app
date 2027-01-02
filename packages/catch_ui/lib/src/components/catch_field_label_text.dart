import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_label_layout.dart';
import 'package:catch_ui/src/components/catch_field_label_text_mode.dart';
import 'package:catch_ui/src/components/catch_field_text_lines.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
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
    required this.style,
    this.mode = CatchFieldLabelTextMode.visible,
    this.maxLines = 1,
  });

  final String label;
  final CatchFieldLabelTextCopy copy;
  final CatchFieldLabelTextMode mode;
  final TextStyle style;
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
    final lines = catchFieldTextLines(context, maxLines);
    final suffixLines = catchFieldTextLines(context, 1);
    final labelText = Text(
      label,
      style: style,
      maxLines: lines.maxLines,
      overflow: lines.overflow,
    );
    if (!isOptional) return labelText;

    // Keep the visible label as its own text node so clients can target the
    // field name without folding the optional qualifier into that name.
    // Regular weight, so the suffix recedes beside the label.
    final suffixStyle = style.copyWith(
      color: CatchTokens.of(context).ink3,
      fontWeight: FontWeight.w400,
    );
    // Large text stacks the two, as it does whatever else shares a line.
    final stacks = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final suffixText = Text(
      stacks ? copy.optionalLabel : copy.optionalSuffix,
      style: suffixStyle,
      maxLines: suffixLines.maxLines,
      overflow: suffixLines.overflow,
    );
    // The qualifier drops under the name when the two do not fit side by
    // side, so neither is cut.
    return Semantics(
      label: copy.optionalSemantics(label),
      excludeSemantics: true,
      child: stacks
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [labelText, suffixText],
            )
          : CatchFieldLabelLayout(
              label: labelText,
              suffix: suffixText,
              separatorWidth: _separatorWidth(context, suffixStyle),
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
