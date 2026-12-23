import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// Every piece of text, in one [CatchTextVariant] role.
///
/// Pick a role, never a size. Colour comes from the ground behind the text
/// (ink on day, the night ink on night, the format's ink on a colour) unless a
/// [tone] is set. The responsive roles read the size class from the nearest
/// [CatchRootScope] (compact outside a root), and the display roles its
/// register ([CatchRootScope.registerOf]). The web `CatchText` takes the same
/// variant, tone, align, maxLines and numeric props.
class CatchText extends StatelessWidget {
  const CatchText(
    this.data, {
    super.key,
    this.variant = CatchTextVariant.body,
    this.tone = CatchTextTone.inherit,
    this.align,
    this.maxLines,
    this.numeric = false,
    this.semanticsLabel,
    this.trailing,
  }) : assert(maxLines == null || maxLines > 0),
       assert(
         trailing == null || semanticsLabel == null,
         'The trailing icon is read with the text; label the icon instead.',
       );

  final String data;
  final CatchTextVariant variant;
  final CatchTextTone tone;
  final TextAlign? align;

  /// Clamps to this many lines and ends the last with an ellipsis.
  final int? maxLines;

  /// Tabular figures, for scores, prices and times that change.
  final bool numeric;
  final String? semanticsLabel;

  /// An icon that says something about the text, such as a verified seal. It
  /// stays on the line of the last word however the text wraps, and is read
  /// aloud after it.
  final CatchIcon? trailing;

  @override
  Widget build(BuildContext context) {
    var style = variant
        .style(
          CatchRootScope.sizeClassOf(context),
          register: CatchRootScope.registerOf(context),
        )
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
              style: TextStyle(
                fontFamily: icon.icon.fontFamily,
                package: icon.icon.fontPackage,
                fontSize: icon.size,
                fontWeight: FontWeight.normal,
                fontVariations: const [],
                letterSpacing: 0,
              ),
            ),
          ],
        ),
        style: style,
        textAlign: align,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      );
    }
    return Text(
      data,
      style: style,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      semanticsLabel: semanticsLabel,
    );
  }
}
