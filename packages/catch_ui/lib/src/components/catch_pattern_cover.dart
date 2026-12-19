import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The five colours a [CatchPatternCover] draws with.
///
/// [start] and [end] are the diagonal wash, [line] the route and the hairline
/// grid, [block] the two soft shapes, and [accent] the two route dots.
@immutable
class CatchPatternCoverColors {
  const CatchPatternCoverColors({
    required this.start,
    required this.end,
    required this.line,
    required this.block,
    required this.accent,
  });

  final Color start;
  final Color end;
  final Color line;
  final Color block;
  final Color accent;

  @override
  bool operator ==(Object other) =>
      other is CatchPatternCoverColors &&
      other.start == start &&
      other.end == end &&
      other.line == line &&
      other.block == block &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(start, end, line, block, accent);
}

/// Artwork for a cover that has no photo: a diagonal wash, a hairline grid,
/// two soft blocks and a route with two stops, under a light-to-dark scrim.
///
/// The caller picks the [colors], usually from a stable seed so the same
/// subject always gets the same cover. An optional [child] sits in the
/// middle, under the scrim, such as an icon tile. The cover fills the space
/// it is given and clips its pattern to that space, so no parent has to.
class CatchPatternCover extends StatelessWidget {
  const CatchPatternCover({super.key, required this.colors, this.child});

  final CatchPatternCoverColors colors;

  /// Centred over the pattern and under the scrim.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final child = this.child;
    return ClipRect(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.start, colors.end],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _CatchPatternCoverPainter(colors)),
            if (child != null) Align(child: child),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    CatchTokens.editorialWhite.withValues(
                      alpha: CatchOpacity.organizerCoverHighlightOverlay,
                    ),
                    CatchTokens.editorialBlack.withValues(
                      alpha: CatchOpacity.organizerCoverLowScrim,
                    ),
                  ],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatchPatternCoverPainter extends CustomPainter {
  const _CatchPatternCoverPainter(this.colors);

  final CatchPatternCoverColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final blockPaint = Paint()
      ..color = colors.block
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * -0.08,
          size.height * 0.52,
          size.width * 0.72,
          size.height * 0.56,
        ),
        Radius.circular(size.shortestSide * 0.18),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.50,
          size.height * -0.12,
          size.width * 0.62,
          size.height * 0.42,
        ),
        Radius.circular(size.shortestSide * 0.16),
      ),
      blockPaint
        ..color = colors.block.withValues(
          alpha: CatchOpacity.organizerCoverPatternBlock,
        ),
    );

    final gridPaint = Paint()
      ..color = colors.line.withValues(
        alpha: CatchOpacity.organizerCoverPatternLine,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = CatchStroke.hairline;
    final gap = size.shortestSide * 0.18;
    for (var x = -size.height; x < size.width + size.height; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        gridPaint,
      );
    }

    final routePaint = Paint()
      ..color = colors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.026
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(size.width * -0.06, size.height * 0.70)
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.58,
        size.width * 0.34,
        size.height * 0.84,
        size.width * 0.58,
        size.height * 0.62,
      )
      ..cubicTo(
        size.width * 0.75,
        size.height * 0.46,
        size.width * 0.90,
        size.height * 0.58,
        size.width * 1.08,
        size.height * 0.42,
      );

    canvas.drawPath(path, routePaint);

    final dotPaint = Paint()
      ..color = colors.accent.withValues(
        alpha: CatchOpacity.organizerCoverPatternDot,
      );
    canvas.drawCircle(
      Offset(size.width * 0.18, size.height * 0.60),
      size.shortestSide * 0.025,
      dotPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.74, size.height * 0.54),
      size.shortestSide * 0.022,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CatchPatternCoverPainter oldDelegate) =>
      oldDelegate.colors != colors;
}
