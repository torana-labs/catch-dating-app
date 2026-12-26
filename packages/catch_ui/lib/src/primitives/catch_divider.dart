import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

enum CatchDividerVariant { section, fieldSection, fieldRow }

/// One token-backed separator for sections and field rows.
///
/// Field rows keep a quieter ink and the text-lane inset.
class CatchDivider extends StatelessWidget {
  const CatchDivider({
    super.key,
    this.variant = CatchDividerVariant.fieldRow,
    this.indent = 0,
    this.endIndent = 0,
    this.color,
  });

  const CatchDivider.section({
    super.key,
    this.indent = 0,
    this.endIndent = 0,
    this.color,
  }) : variant = CatchDividerVariant.section;

  const CatchDivider.fieldRow({
    super.key,
    this.indent = CatchLayout.fieldRowTextLaneInset,
    this.endIndent = 0,
    this.color,
  }) : variant = CatchDividerVariant.fieldRow;

  final CatchDividerVariant variant;
  final double indent;
  final double endIndent;
  final Color? color;

  static Color colorFor(CatchTokens tokens, CatchDividerVariant variant) {
    return switch (variant) {
      CatchDividerVariant.section => tokens.line,
      CatchDividerVariant.fieldSection => tokens.line,
      CatchDividerVariant.fieldRow => tokens.line.withValues(
        // `line` already carries the theme-specific alpha (8% in light,
        // 13% in dark). Replacing it with 38% made every row rule much darker
        // than both the token and the intended color-mix. Scale the existing
        // alpha so the field-row variant is genuinely quieter than a section.
        alpha: tokens.line.a * CatchOpacity.fieldRowDivider,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
        child: ColoredBox(
          color: color ?? colorFor(tokens, variant),
          child: const SizedBox(height: CatchStroke.hairline),
        ),
      ),
    );
  }
}
