import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:flutter/widgets.dart';

/// A picture that fills its frame, with an optional overlay on it. It has the
/// corners of a tile in the same place.
class CatchPosterImage extends StatelessWidget {
  const CatchPosterImage({super.key, required this.media, this.mediaOverlay});

  final Widget media;
  final Widget? mediaOverlay;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: CatchSurface.tileCornersOf(context),
    child: Stack(fit: StackFit.expand, children: [media, ?mediaOverlay]),
  );
}
