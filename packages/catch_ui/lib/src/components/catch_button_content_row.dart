import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_text_fit_layout.dart';
import 'package:material_ui/material_ui.dart';

/// What the row shows: its label, or its spinner while a command runs.
enum CatchButtonContentRowMode { label, loading }

/// A button's icon, label and trailing icon.
///
/// The label is never drawn smaller than its text style: one too long for the
/// button takes another line, between words. Only enlarged system text gives
/// some of its size back, and only to keep a word whole.
class CatchButtonContentRow extends StatelessWidget {
  const CatchButtonContentRow({
    super.key,
    required this.label,
    required this.color,
    required this.textStyle,
    this.leading,
    this.trailing,
    this.gap = CatchSpacing.micro6,
    this.fullWidth = false,
    this.textAlign = TextAlign.center,
    this.mode = CatchButtonContentRowMode.label,
  });

  final String label;
  final Color color;
  final Widget? leading;

  /// An icon after the label, such as open-external on "Open Razorpay".
  final Widget? trailing;
  final double gap;
  final bool fullWidth;
  final TextStyle textStyle;

  /// Where the shorter line of a label on two lines stands.
  final TextAlign textAlign;

  /// Loading draws the spinner, in the row's colour, centred over the label.
  /// The label stays laid out, unseen, so the button keeps the width it had.
  final CatchButtonContentRowMode mode;

  @override
  Widget build(BuildContext context) {
    final iconWidget = leading;
    final style = textStyle.copyWith(color: color);
    final scaler = MediaQuery.textScalerOf(context);
    final text = Text(
      label,
      textAlign: textAlign,
      // Two lines are as wide as the longer one, so the icon stays beside it.
      textWidthBasis: TextWidthBasis.longestLine,
      style: style,
    );
    final size = style.fontSize;
    final labelWidget = size == null || scaler.scale(size) <= size
        ? text
        : CatchTextFitLayout(textScaler: scaler, fontSize: size, child: text);
    final content = Row(
      mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (iconWidget != null) ...[
          IconTheme(
            data: IconThemeData(color: color, size: CatchIconSize.md),
            child: iconWidget,
          ),
          SizedBox(width: gap),
        ],
        Flexible(child: labelWidget),
        if (trailing case final trailing?) ...[
          SizedBox(width: gap),
          IconTheme(
            data: IconThemeData(color: color, size: CatchIconSize.md),
            child: trailing,
          ),
        ],
      ],
    );

    if (mode == CatchButtonContentRowMode.label) return content;
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: content,
          ),
        ),
        CatchLoadingIndicator.dots(color: color),
      ],
    );
  }
}
