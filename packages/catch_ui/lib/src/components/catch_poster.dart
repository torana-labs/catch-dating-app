import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:material_ui/material_ui.dart';

/// Poster media framed with the poster radius and an optional overlay.
class CatchPosterImage extends StatelessWidget {
  const CatchPosterImage({
    super.key,
    required this.media,
    this.mediaOverlay,
    this.radius,
  });

  final Widget media;
  final Widget? mediaOverlay;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(
        radius ?? CatchLayout.posterMediaRadius,
      ),
      child: Stack(fit: StackFit.expand, children: [media, ?mediaOverlay]),
    );
  }
}
