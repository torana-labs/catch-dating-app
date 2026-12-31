import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Photo scrim gradients for readable text and chrome over media.
///
/// Always pointer-transparent.
class CatchMediaOverlay extends StatelessWidget {
  /// Detail-screen hero: editorial dark, heavier at the top.
  const CatchMediaOverlay.detailHero({super.key})
    : _stops = const [0.0, 0.45, 1.0],
      base = null,
      _alphas = const [
        CatchOpacity.photoScrimLight,
        CatchOpacity.photoScrimMedium,
        CatchOpacity.onDarkMuted,
      ];

  /// Floating controls over a map: the page's own ground, solid enough behind
  /// the controls for a title to read on any tile, then clear.
  const CatchMediaOverlay.mapChrome({super.key, required this.base})
    : _stops = const [0.0, 0.6, 1.0],
      _alphas = const [
        CatchOpacity.mapOverlayChromeFill,
        CatchOpacity.scrimFill,
        CatchOpacity.none,
      ];

  final List<double> _stops;
  final List<double> _alphas;
  final Color? base;

  @override
  Widget build(BuildContext context) {
    final resolvedBase = base ?? CatchTokens.editorialBlack;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: _stops,
            colors: [
              for (final alpha in _alphas)
                resolvedBase.withValues(alpha: alpha),
            ],
          ),
        ),
      ),
    );
  }
}
