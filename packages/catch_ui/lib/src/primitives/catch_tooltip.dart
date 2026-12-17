import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// Whether a screen reader hears the tooltip message.
enum CatchTooltipMode {
  /// The message is read aloud with the child. Use it when the child has no
  /// label of its own, such as a bare star in a rating row.
  announced,

  /// The child already carries the label, so the message is shown only.
  /// Use it on a labelled control to avoid reading the same words twice.
  silent,
}

/// A short hint shown on hover, long press or keyboard focus.
///
/// It names what the child does or why it is unavailable, in a few words.
/// The bubble is an ink chip with surface text, so it inverts with the theme:
/// dark on day screens and light at night. An empty message draws the child
/// alone, so callers can pass a reason only when there is one.
class CatchTooltip extends StatelessWidget {
  const CatchTooltip({
    super.key,
    required this.message,
    required this.child,
    this.mode = CatchTooltipMode.announced,
  });

  /// The hint, in sentence case and a few words.
  final String message;

  /// The control or mark the hint explains.
  final Widget child;

  /// Whether a screen reader hears [message]. Defaults to
  /// [CatchTooltipMode.announced].
  final CatchTooltipMode mode;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return child;
    final t = CatchTokens.of(context);
    return Tooltip(
      message: message,
      excludeFromSemantics: mode == CatchTooltipMode.silent,
      decoration: BoxDecoration(
        color: t.ink,
        borderRadius: BorderRadius.circular(CatchRadius.sm),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: CatchSpacing.s3,
        vertical: CatchSpacing.s2,
      ),
      margin: const EdgeInsets.symmetric(horizontal: CatchSpacing.s4),
      textStyle: CatchTextStyles.supporting(context, color: t.surface),
      child: child,
    );
  }
}
