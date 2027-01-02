import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_baseline_overhang_layout.dart';
import 'package:catch_ui/src/components/catch_section_action.dart';
import 'package:catch_ui/src/components/catch_section_header.dart';
import 'package:catch_ui/src/components/catch_sheet_header_variant.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Sheet heading with plain or branded glyph presentation, and an [action] or
/// a [trailing] widget at its end.
///
/// What is at the end sits on the title's line without making it taller, so
/// the sheet doesn't move when a link such as "Reset all" comes and goes.
class CatchSheetHeader extends StatelessWidget {
  const CatchSheetHeader({
    super.key,
    this.title,
    this.subtitle,
    this.action,
    this.trailing,
  }) : assert(action == null || trailing == null),
       _glyph = null,
       variant = CatchSheetHeaderVariant.plain;
  const CatchSheetHeader.branded({
    super.key,
    required IconData this._glyph,
    this.title,
    this.subtitle,
    this.trailing,
  }) : action = null,
       variant = CatchSheetHeaderVariant.branded;

  final String? title;
  final String? subtitle;
  final CatchSectionAction? action;
  final Widget? trailing;
  final CatchSheetHeaderVariant variant;
  final IconData? _glyph;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    final subtitle = this.subtitle;
    final sentence = subtitle == null || subtitle.isEmpty
        ? null
        : CatchText(
            subtitle,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
    if (trailing == null && _glyph == null) {
      return CatchOverhangStack(
        direction: Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: CatchSpacing.micro2,
        children: [
          if (title != null && title.isNotEmpty)
            CatchSectionHeader(
              title,
              variant: CatchTextVariant.titleBar,
              action: action,
            ),
          // The link's tap area reaches over the sentence.
          if (sentence != null) IgnorePointer(child: sentence),
        ],
      );
    }
    final t = CatchTokens.of(context);
    final branded = variant == CatchSheetHeaderVariant.branded;
    final stackTrailing =
        trailing != null && MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final header = CatchOverhangStack(
      direction: Axis.horizontal,
      crossAxisAlignment: branded
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (branded) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.ink,
              borderRadius: BorderRadius.circular(CatchRadius.sm),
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
              if (title != null && title.isNotEmpty)
                CatchSectionHeader(title, variant: CatchTextVariant.titleBar),
              if (sentence != null) ...[gapH2, sentence],
            ],
          ),
        ),
        if (trailing != null && !stackTrailing) ...[
          const SizedBox(width: CatchLayout.sheetHeaderGap),
          if (branded)
            trailing!
          else
            CatchBaselineOverhangLayout(child: trailing!),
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
