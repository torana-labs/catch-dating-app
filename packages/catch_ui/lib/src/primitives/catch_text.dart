import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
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
    this.fitWords = false,
    this.semanticsLabel,
    this.trailing,
  }) : assert(maxLines == null || maxLines > 0),
       assert(
         trailing == null || semanticsLabel == null,
         'The trailing icon is read with the text; label the icon instead.',
       );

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
            register: CatchRootScope.registerOf(context),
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
  /// it would otherwise be cut in two.
  final bool fitWords;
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
    Text text({TextScaler? scaler}) => Text(
      data,
      style: style,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      semanticsLabel: semanticsLabel,
      textScaler: scaler,
    );
    final size = style.fontSize;
    if (!fitWords || size == null || scaler.scale(size) <= size) return text();
    return LayoutBuilder(
      builder: (context, constraints) {
        final merged = DefaultTextStyle.of(context).style.merge(style);
        final painter = TextPainter(textDirection: Directionality.of(context));
        // Never below the size it has without enlarged text. Letter spacing
        // does not scale, so one step can fall just short.
        var scale = scaler.scale(size) / size;
        for (var step = 0; step < 4 && scale > 1; step += 1) {
          painter
            ..text = TextSpan(text: data, style: merged)
            ..textScaler = TextScaler.linear(scale)
            ..layout();
          final word = painter.minIntrinsicWidth;
          if (word <= constraints.maxWidth) break;
          scale = math.max(1, scale * constraints.maxWidth / word * 0.99);
        }
        painter.dispose();
        return text(
          scaler: scale == scaler.scale(size) / size
              ? null
              : TextScaler.linear(scale),
        );
      },
    );
  }
}
