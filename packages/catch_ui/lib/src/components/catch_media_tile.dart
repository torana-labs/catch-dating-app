import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:material_ui/material_ui.dart';

/// One picture's place in an ordered set of photos: a tile-filled box whose
/// rounded corners clip everything it holds, so the photo, its corner controls
/// and a [CatchMediaStatusBanner] along its foot share one edge.
///
/// [children] stack over the fill and fill the tile, first at the back: the
/// photo, then anything positioned over it. [onPress] presses the whole tile,
/// over its children, with the shared press feedback; a pressable tile holds no
/// controls of its own. The press is one button to a screen reader, named
/// [semanticLabel]; children that show the same name should exclude their own
/// semantics.
class CatchMediaTile extends StatelessWidget {
  const CatchMediaTile({
    super.key,
    this.children = const [],
    this.onPress,
    this.semanticLabel,
  });

  final List<Widget> children;
  final VoidCallback? onPress;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final onPress = this.onPress;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(CatchRadius.md)),
      child: ColoredBox(
        color: CatchTokens.of(context).tile,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ...children,
            if (onPress != null)
              CatchSurface(
                block: CatchSurfaceBlock.plain,
                onPress: onPress,
                semanticLabel: semanticLabel,
                child: const SizedBox.expand(),
              ),
          ],
        ),
      ),
    );
  }
}

/// A photo's upload state along the foot of its [CatchMediaTile]: [label] on
/// an ink scrim, after a spinner while [busy], on a danger scrim once
/// [failed]. [onPress] makes the strip a button, such as a failed upload's
/// retry. A screen reader hears one node, named [semanticLabel] or else
/// [label]: a button with a tap action when [onPress] is set, plain text
/// otherwise.
class CatchMediaStatusBanner extends StatelessWidget {
  const CatchMediaStatusBanner({
    super.key,
    required this.label,
    this.busy = false,
    this.failed = false,
    this.onPress,
    this.semanticLabel,
  });

  final String label;
  final bool busy;
  final bool failed;
  final VoidCallback? onPress;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final onPress = this.onPress;
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CatchSpacing.s2,
        vertical: CatchSpacing.micro6,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy) ...[
            SizedBox.square(
              dimension: CatchIconSize.xs,
              child: CatchLoadingIndicator(color: t.surface),
            ),
            gapW6,
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CatchTextStyles.monoLabel(context, color: t.surface),
            ),
          ),
        ],
      ),
    );
    return ColoredBox(
      color: (failed ? t.danger : t.ink).withValues(
        alpha: CatchOpacity.hostMediaStatusScrim,
      ),
      child: onPress == null
          ? Semantics(
              label: semanticLabel ?? label,
              excludeSemantics: true,
              child: content,
            )
          : Stack(
              children: [
                ExcludeSemantics(child: content),
                Positioned.fill(
                  child: CatchSurface(
                    block: CatchSurfaceBlock.plain,
                    onPress: onPress,
                    semanticLabel: semanticLabel ?? label,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
    );
  }
}
