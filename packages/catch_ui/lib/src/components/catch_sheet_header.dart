import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_sheet_header_variant.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Sheet heading with plain or branded glyph presentation and a trailing slot.
class CatchSheetHeader extends StatelessWidget {
  const CatchSheetHeader({super.key, this.title, this.subtitle, this.trailing})
    : _glyph = null,
      variant = CatchSheetHeaderVariant.plain;
  const CatchSheetHeader.branded({
    super.key,
    required IconData this._glyph,
    this.title,
    this.subtitle,
    this.trailing,
  }) : variant = CatchSheetHeaderVariant.branded;

  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final CatchSheetHeaderVariant variant;
  final IconData? _glyph;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final branded = variant == CatchSheetHeaderVariant.branded;
    final stackTrailing =
        trailing != null && MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final header = Row(
      crossAxisAlignment: branded || !(subtitle?.isNotEmpty ?? false)
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (branded) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.ink,
              borderRadius: BorderRadius.circular(
                CatchLayout.sheetGlyphTileRadius,
              ),
            ),
            child: SizedBox.square(
              dimension: CatchLayout.sheetGlyphTileSize,
              child: Icon(
                _glyph,
                size: CatchLayout.sheetGlyphIconSize,
                color: t.primaryInk,
              ),
            ),
          ),
          const SizedBox(width: CatchLayout.sheetHeaderGap),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title?.isNotEmpty ?? false)
                CatchText(
                  title!,
                  variant: CatchTextVariant.titleBar,
                  tone: CatchTextTone.primary,
                ),
              if (subtitle?.isNotEmpty ?? false) ...[
                gapH2,
                CatchText(
                  subtitle!,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null && !stackTrailing) ...[
          const SizedBox(width: CatchLayout.sheetHeaderGap),
          trailing!,
        ],
      ],
    );
    if (!stackTrailing) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        header,
        const SizedBox(height: CatchLayout.sheetHeaderGap),
        Align(alignment: AlignmentDirectional.centerStart, child: trailing),
      ],
    );
  }
}
