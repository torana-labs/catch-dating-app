import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_section_part.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_sheet_scope.dart';
import 'package:catch_ui/src/primitives/catch_text_fit_layout.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:catch_ui/src/primitives/catch_unbroken_text.dart';
import 'package:flutter/widgets.dart';

/// Every piece of text, in one [CatchTextVariant] role.
///
/// Pick a role, never a size. Colour comes from the ground behind the text
/// (ink on day, the night ink on night, the format's ink on a colour) unless a
/// [tone] is set. The responsive roles read the size class from the nearest
/// [CatchRootScope] (compact outside a root), and the display roles its
/// register ([CatchRootScope.registerOf]). The web `CatchText` takes the same
/// variant, tone, align, maxLines and numeric props.
class CatchText extends StatelessWidget implements CatchSectionPart {
  const CatchText(
    this.data, {
    super.key,
    this.variant = CatchTextVariant.body,
    this.tone = CatchTextTone.inherit,
    this.align,
    this.maxLines,
    this.numeric = false,
    this.fitWords = false,
    this.trailing,
  }) : assert(maxLines == null || maxLines > 0);

  /// How wide [text] is on one line in [variant].
  static double lineWidth(
    BuildContext context,
    String text,
    CatchTextVariant variant,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(
          variant.style(
            CatchRootScope.sizeClassOf(context),
            register: _registerOf(context, variant),
          ),
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  /// A heading inside a sheet takes the quiet look in every register, so it
  /// stays under the sheet's own title.
  static CatchRegister _registerOf(
    BuildContext context,
    CatchTextVariant variant,
  ) => variant == CatchTextVariant.sectionTitle && CatchSheetScope.of(context)
      ? CatchRegister.quiet
      : CatchRootScope.registerOf(context);

  @override
  CatchSectionPartVariant get sectionRole => CatchSectionPartVariant.text;

  final String data;
  final CatchTextVariant variant;
  final CatchTextTone tone;
  final TextAlign? align;

  /// Clamps to this many lines and ends the last with an ellipsis.
  final int? maxLines;

  /// Tabular figures, for scores, prices and times that change.
  final bool numeric;

  /// For a column that cannot get wider, such as a table's or a bar title's:
  /// at large text sizes the type shrinks until the longest word fits, where
  /// it would otherwise be cut in two. The display roles always do.
  final bool fitWords;

  /// An icon that says something about the text, such as a verified seal. It
  /// stays on the line of the last word however the text wraps, and is read
  /// aloud after it.
  final CatchIcon? trailing;

  @override
  Widget build(BuildContext context) {
    final register = _registerOf(context, variant);
    // In the quiet register a heading is as large as the rows under it, so the
    // secondary ink is what sets it apart.
    final tone =
        this.tone == CatchTextTone.inherit &&
            variant == CatchTextVariant.sectionTitle &&
            register == CatchRegister.quiet
        ? CatchTextTone.secondary
        : this.tone;
    var style = variant
        .style(CatchRootScope.sizeClassOf(context), register: register)
        .copyWith(color: tone.color(CatchTokens.of(context)));
    if (numeric) {
      style = style.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    }
    final icon = trailing;
    if (icon != null) {
      return Text.rich(
        TextSpan(
          // A no-break space holds the icon to the last word. The icon is a
          // character of its font: a line may always break before a widget.
          text: '$data\u00A0',
          children: [
            TextSpan(
              text: String.fromCharCode(icon.icon.codePoint),
              semanticsLabel: icon.label ?? '',
              style: CatchTextStyles.iconGlyph(icon.icon, size: icon.size),
            ),
          ],
        ),
        style: style,
        textAlign: align,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      );
    }
    final scaler = MediaQuery.textScalerOf(context);
    final overflow = maxLines == null ? null : TextOverflow.ellipsis;
    // In a column that can't get wider a date gives way at its space.
    final text = !fitWords && CatchUnbrokenText.changes(data)
        ? CatchUnbrokenText(
            data,
            style: style,
            textAlign: align,
            maxLines: maxLines,
            overflow: overflow,
          )
        : Text(
            data,
            style: style,
            textAlign: align,
            maxLines: maxLines,
            overflow: overflow,
          );
    final size = style.fontSize;
    return size != null &&
            (fitWords || variant.isDisplay) &&
            scaler.scale(size) > size
        ? CatchTextFitLayout(textScaler: scaler, fontSize: size, child: text)
        : text;
  }
}
