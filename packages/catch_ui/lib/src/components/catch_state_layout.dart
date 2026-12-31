// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_icon_tile.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// What a page or a section says in place of its content, for an empty state
/// and a failed one alike: an icon in a grey circle, a title, a sentence, then
/// what to do about it. Only the icon's color tells the two apart.
class CatchStateLayout extends StatelessWidget {
  const CatchStateLayout({
    super.key,
    required this.icon,
    required this.failed,
    required this.title,
    required this.message,
    required this.actions,
    this.footer,
  });

  final IconData? icon;

  /// A failure draws its icon in red.
  final bool failed;
  final String? title;
  final String? message;
  final List<Widget> actions;
  final Widget? footer;

  /// The widest a sentence runs before it is hard to read centered.
  static const double _maxWidth = 420;
  static const double _circle = 64;
  static const double _glyph = 28;

  /// An unhandled error can put a stack trace in the message.
  static const int _messageLines = 8;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final icon = this.icon;
    final title = this.title ?? '';
    final message = this.message ?? '';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: CatchSpacing.s5,
        children: [
          if (icon != null)
            CatchIconTile(
              icon: icon,
              iconColor: failed ? t.danger : t.ink2,
              // In a box the circle takes the box's next step.
              backgroundColor: CatchBoxScope.of(context) ? t.nested : t.tile,
              borderColor: Colors.transparent,
              size: _circle,
              iconSize: _glyph,
              radius: CatchRadius.pill,
            ),
          if (title.isNotEmpty || message.isNotEmpty)
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: CatchSpacing.s1,
              children: [
                if (title.isNotEmpty)
                  CatchText(
                    title,
                    variant: CatchTextVariant.titleBar,
                    align: TextAlign.center,
                  ),
                if (message.isNotEmpty)
                  CatchText(
                    message,
                    tone: CatchTextTone.secondary,
                    align: TextAlign.center,
                    maxLines: _messageLines,
                  ),
              ],
            ),
          if (actions.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: CatchSpacing.s3,
              runSpacing: CatchSpacing.s2,
              children: actions,
            ),
          ?footer,
        ],
      ),
    );
  }
}
