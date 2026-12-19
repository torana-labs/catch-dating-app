import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One mark a [CatchCelebrationOverlay] draws: an oval centered on a point, or a
/// spoke swung out from a point.
@immutable
class CatchCelebrationMark {
  /// A round mark of [extent] centered on [center].
  const CatchCelebrationMark.dot({
    required Offset center,
    required double extent,
    required this.color,
  }) : origin = center,
       width = extent,
       length = extent,
       angle = 0,
       _spoke = false;

  /// A thin oval of [width] and [length] that starts at [origin] and points
  /// up, turned clockwise by [angle] radians about [origin].
  const CatchCelebrationMark.spoke({
    required this.origin,
    required this.angle,
    required this.length,
    required this.width,
    required this.color,
  }) : _spoke = true;

  final Offset origin;
  final double angle;
  final double length;
  final double width;
  final Color color;
  final bool _spoke;

  @override
  bool operator ==(Object other) =>
      other is CatchCelebrationMark &&
      other.origin == origin &&
      other.angle == angle &&
      other.length == length &&
      other.width == width &&
      other.color == color &&
      other._spoke == _spoke;

  @override
  int get hashCode => Object.hash(origin, angle, length, width, color, _spoke);
}

/// A full-bleed celebration scene that never takes input: its media, an edge
/// vignette, the caller's marks and a white flash, drawn in that order.
///
/// The caller owns the choreography. [marksBuilder] lays out the marks for the size the
/// scene receives and passes the current [vignette] and [flash] strengths.
class CatchCelebrationOverlay extends StatelessWidget {
  const CatchCelebrationOverlay({
    super.key,
    required this.marksBuilder,
    this.media,
    this.vignette = 0,
    this.flash = 0,
    this.semanticLabel,
  });

  /// Lays out the marks for the scene's size.
  final List<CatchCelebrationMark> Function(Size size) marksBuilder;

  /// Drawn first and stretched to fill the scene, such as an animation.
  final Widget? media;

  /// How dark the edges get, from 0 (none) to 1.
  final double vignette;

  /// How strong the white flash is, from 0 (none) to 1.
  final double flash;
  final String? semanticLabel;

  static const Alignment _vignetteCenter = Alignment(0, -0.16);
  static const double _vignetteRadius = 0.92;
  static const List<double> _vignetteStops = [0.34, 1.0];

  @override
  Widget build(BuildContext context) {
    final vignetteAlpha = vignette.clamp(0.0, 1.0);
    final flashAlpha = flash.clamp(0.0, 1.0);
    return IgnorePointer(
      child: Semantics(
        label: semanticLabel,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ?media,
            if (vignetteAlpha > 0)
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => RadialGradient(
                  center: _vignetteCenter,
                  radius: _vignetteRadius,
                  colors: [
                    CatchTokens.editorialBlack.withValues(
                      alpha: CatchOpacity.none,
                    ),
                    CatchTokens.editorialBlack.withValues(alpha: vignetteAlpha),
                  ],
                  stops: _vignetteStops,
                ).createShader(bounds),
                child: const ColoredBox(color: CatchTokens.editorialBlack),
              ),
            CustomPaint(painter: _CatchCelebrationMarksPainter(marksBuilder)),
            if (flashAlpha > 0)
              ColoredBox(
                color: CatchTokens.editorialWhite.withValues(
                  alpha: flashAlpha * CatchOpacity.revealCinematicFlash,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CatchCelebrationMarksPainter extends CustomPainter {
  _CatchCelebrationMarksPainter(this.marksBuilder);

  final List<CatchCelebrationMark> Function(Size size) marksBuilder;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final mark in marksBuilder(size)) {
      paint.color = mark.color;
      if (!mark._spoke) {
        canvas.drawOval(
          Rect.fromCenter(
            center: mark.origin,
            width: mark.width,
            height: mark.length,
          ),
          paint,
        );
        continue;
      }
      canvas
        ..save()
        ..translate(mark.origin.dx, mark.origin.dy)
        ..rotate(mark.angle)
        ..drawOval(
          Rect.fromLTWH(-mark.width / 2, -mark.length, mark.width, mark.length),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_CatchCelebrationMarksPainter oldDelegate) =>
      oldDelegate.marksBuilder != marksBuilder;
}
