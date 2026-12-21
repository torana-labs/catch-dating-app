import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_metadata_text.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:material_ui/material_ui.dart';

/// One picture's place in an ordered set of photos: a tile-filled box whose
/// rounded corners clip everything it holds, so the photo, its corner controls
/// and a [CatchMediaStatusBanner] along its foot share one edge.
///
/// [children] stack over the fill and fill the tile, first at the back: the
/// photo, then anything positioned over it. [onPress] presses the whole tile,
/// over its children, with the shared press feedback; a pressable tile holds no
/// controls of its own.
class CatchMediaTile extends StatelessWidget {
  const CatchMediaTile({super.key, this.children = const [], this.onPress});

  final List<Widget> children;
  final VoidCallback? onPress;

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
/// retry; the caller names it to a screen reader.
class CatchMediaStatusBanner extends StatelessWidget {
  const CatchMediaStatusBanner({
    super.key,
    required this.label,
    this.busy = false,
    this.failed = false,
    this.onPress,
  });

  final String label;
  final bool busy;
  final bool failed;
  final VoidCallback? onPress;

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
          Flexible(child: CatchMetadataText(label, color: t.surface)),
        ],
      ),
    );
    return ColoredBox(
      color: (failed ? t.danger : t.ink).withValues(
        alpha: CatchOpacity.hostMediaStatusScrim,
      ),
      child: onPress == null
          ? content
          : Stack(
              children: [
                content,
                Positioned.fill(
                  child: CatchSurface(
                    block: CatchSurfaceBlock.plain,
                    onPress: onPress,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
    );
  }
}
