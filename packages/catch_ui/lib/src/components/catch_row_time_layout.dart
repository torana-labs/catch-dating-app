// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The clock time a `CatchIndexRow` starts with, and what it stands beside.
class CatchRowTimeLayout extends StatelessWidget {
  /// Ahead of a marker, its [child], in a column that the line between markers
  /// runs past.
  const CatchRowTimeLayout.ahead(
    this.time, {
    super.key,
    required Widget child,
    required double this.width,
  }) : beside = child,
       lineHeight = null;

  /// On the [title]'s first line, [lineHeight] tall, so everything under the
  /// title has the row's whole width. Large text puts it on a line above.
  const CatchRowTimeLayout.onTitle(
    this.time, {
    super.key,
    required Widget title,
    required double this.lineHeight,
  }) : beside = title,
       width = null;

  final String time;
  final Widget beside;
  final double? width;
  final double? lineHeight;

  static const _variant = CatchTextVariant.bodySmall;
  static final _digits = RegExp(r'\d+');

  /// The room [time] takes on a title's line. "7:30" takes that of "10:30", so
  /// the titles of a list line up.
  static double widthOnTitle(BuildContext context, String time) =>
      CatchText.lineWidth(context, time.replaceAll(_digits, '00'), _variant) +
      CatchSpacing.s3;

  @override
  Widget build(BuildContext context) {
    final text = CatchText(
      time,
      variant: _variant,
      tone: CatchTextTone.secondary,
      numeric: true,
      maxLines: 1,
    );
    final lineHeight = this.lineHeight;
    if (lineHeight == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: CatchSpacing.s3,
        children: [
          SizedBox(
            width: width,
            // A time a hair wider than its column shrinks to fit instead of
            // ending in "…" ("10:0…").
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: text,
            ),
          ),
          beside,
        ],
      );
    }
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.6) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [text, beside],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: lineHeight,
          width: widthOnTitle(context, time),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: text,
          ),
        ),
        Expanded(child: beside),
      ],
    );
  }
}
