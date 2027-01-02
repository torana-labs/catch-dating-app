import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar_variant.dart';
import 'package:material_ui/material_ui.dart';

enum CatchAvatarViewportMode { clip, label }

/// Shared avatar clipping and label allocation. Labels fit inside
/// the inscribed content square so larger text cannot wrap behind a circle.
class CatchAvatarViewport extends StatelessWidget {
  const CatchAvatarViewport({
    super.key,
    required this.size,
    required this.child,
    this.variant = CatchAvatarVariant.circle,
  }) : mode = CatchAvatarViewportMode.clip;

  const CatchAvatarViewport.label({
    super.key,
    required this.size,
    required this.child,
  }) : mode = CatchAvatarViewportMode.label,
       variant = CatchAvatarVariant.circle;

  final double size;
  final Widget child;
  final CatchAvatarVariant variant;
  final CatchAvatarViewportMode mode;

  @override
  Widget build(BuildContext context) {
    if (mode == CatchAvatarViewportMode.label) {
      final extent = size * CatchLayout.avatarLabelContentScale;
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: extent, maxHeight: extent),
            child: DefaultTextHeightBehavior(
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      );
    }
    final sized = SizedBox.square(dimension: size, child: child);
    return switch (variant) {
      CatchAvatarVariant.circle => ClipOval(child: sized),
      CatchAvatarVariant.square => ClipRRect(
        borderRadius: BorderRadius.circular(CatchRadius.md),
        child: sized,
      ),
    };
  }
}
