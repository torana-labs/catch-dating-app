import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The line motif a [CatchActivityCover] draws over its duotone, one per kind
/// of activity: route dots for a run, court lines for a court sport.
enum CatchActivityCoverVariant {
  routeDots,
  routeDashes,
  stepDots,
  courtLines,
  glassGrid,
  courtArcs,
  shuttleStrokes,
  wheelArcs,
  rhythmRings,
  mandalaArcs,
  barMarks,
  plateCircles,
  quizCards,
  neonDots,
  overlapCircles,
  stampGrid,
}

/// An activity's artwork where an event has no photo: a duotone from [accent]
/// to [deep], the activity's pattern ([variant]) in white over it, and its
/// [icon] large in a corner. [dense] adds a third band, back to [accent], for
/// small thumbnails. [iconAlignment], [iconSize], [iconOpacity] and
/// [patternOpacity] place and weigh the glyph and the pattern.
class CatchActivityCover extends StatelessWidget {
  const CatchActivityCover({
    super.key,
    required this.accent,
    required this.deep,
    required this.variant,
    required this.icon,
    this.dense = false,
    this.iconAlignment = Alignment.bottomRight,
    this.iconSize = CatchLayout.activityCoverGlyphExtent,
    this.iconOpacity = CatchOpacity.activityArtworkGlyph,
    this.patternOpacity = CatchOpacity.activityArtworkPattern,
  });

  final Color accent;
  final Color deep;
  final CatchActivityCoverVariant variant;
  final IconData icon;
  final bool dense;
  final Alignment iconAlignment;
  final double iconSize;
  final double iconOpacity;
  final double patternOpacity;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              // Confident mid-tone duotone (pigment → deep), not a pastel sweep.
              colors: dense ? [accent, deep, accent] : [accent, deep],
              stops: dense ? const [0, 0.6, 1] : null,
            ),
          ),
          child: const SizedBox.expand(),
        ),
        CustomPaint(
          painter: _CatchActivityPatternPainter(
            pattern: variant,
            color: CatchTokens.editorialWhite.withValues(alpha: patternOpacity),
          ),
        ),
        Align(
          alignment: iconAlignment,
          child: Padding(
            padding: CatchInsets.tileContent,
            child: Icon(
              icon,
              size: iconSize,
              color: CatchTokens.editorialWhite.withValues(alpha: iconOpacity),
            ),
          ),
        ),
      ],
    );
  }
}

class _CatchActivityPatternPainter extends CustomPainter {
  const _CatchActivityPatternPainter({
    required this.pattern,
    required this.color,
  });

  final CatchActivityCoverVariant pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (pattern) {
      case CatchActivityCoverVariant.routeDots:
        for (var x = 16.0; x < size.width; x += 28) {
          final y = size.height * 0.52 + math.sin(x / 26) * 16;
          canvas.drawCircle(Offset(x, y), 1.8, fill);
        }
      case CatchActivityCoverVariant.routeDashes:
        for (var x = 8.0; x < size.width; x += 28) {
          final y = size.height * 0.5 + math.sin(x / 30) * 18;
          canvas.drawLine(Offset(x, y), Offset(x + 12, y + 4), paint);
        }
      case CatchActivityCoverVariant.stepDots:
        for (var x = 18.0; x < size.width; x += 32) {
          canvas
            ..drawCircle(Offset(x, size.height * 0.42), 2, fill)
            ..drawCircle(Offset(x + 12, size.height * 0.58), 2, fill);
        }
      case CatchActivityCoverVariant.courtLines:
        canvas
          ..drawRect(
            Rect.fromLTWH(18, 18, size.width - 36, size.height - 36),
            paint,
          )
          ..drawLine(
            Offset(size.width / 2, 18),
            Offset(size.width / 2, size.height - 18),
            paint,
          )
          ..drawLine(
            Offset(18, size.height / 2),
            Offset(size.width - 18, size.height / 2),
            paint,
          );
      case CatchActivityCoverVariant.glassGrid:
        for (var x = 18.0; x < size.width; x += 34) {
          canvas.drawLine(
            Offset(x, 10),
            Offset(x - 22, size.height - 10),
            paint,
          );
        }
        for (var y = 18.0; y < size.height; y += 28) {
          canvas.drawLine(
            Offset(10, y),
            Offset(size.width - 10, y + 10),
            paint,
          );
        }
      case CatchActivityCoverVariant.courtArcs:
        for (var radius = 36.0; radius < size.width; radius += 42) {
          canvas.drawArc(
            Rect.fromCircle(
              center: Offset(size.width / 2, size.height),
              radius: radius,
            ),
            math.pi,
            math.pi,
            false,
            paint,
          );
        }
      case CatchActivityCoverVariant.shuttleStrokes:
        for (var x = 22.0; x < size.width; x += 42) {
          canvas
            ..drawLine(Offset(x, 20), Offset(x + 18, size.height - 20), paint)
            ..drawLine(
              Offset(x + 10, 26),
              Offset(x + 26, size.height - 26),
              paint,
            );
        }
      case CatchActivityCoverVariant.wheelArcs:
        for (var x = 24.0; x < size.width; x += 66) {
          canvas.drawCircle(Offset(x, size.height * 0.68), 22, paint);
        }
      case CatchActivityCoverVariant.rhythmRings:
        for (var radius = 16.0; radius < size.shortestSide; radius += 22) {
          canvas.drawCircle(
            Offset(size.width * 0.22, size.height * 0.42),
            radius,
            paint,
          );
        }
      case CatchActivityCoverVariant.mandalaArcs:
        for (var i = 0; i < 5; i += 1) {
          canvas.drawArc(
            Rect.fromCircle(
              center: Offset(size.width * 0.28, size.height * 0.5),
              radius: 22.0 + i * 16,
            ),
            -math.pi / 3,
            math.pi * 1.3,
            false,
            paint,
          );
        }
      case CatchActivityCoverVariant.barMarks:
        for (var x = 20.0; x < size.width; x += 34) {
          canvas.drawLine(
            Offset(x, size.height * 0.35),
            Offset(x, size.height * 0.68),
            paint,
          );
          canvas.drawLine(
            Offset(x - 8, size.height * 0.5),
            Offset(x + 8, size.height * 0.5),
            paint,
          );
        }
      case CatchActivityCoverVariant.plateCircles:
        for (var x = 28.0; x < size.width; x += 64) {
          canvas
            ..drawCircle(Offset(x, size.height * 0.48), 18, paint)
            ..drawCircle(Offset(x, size.height * 0.48), 7, paint);
        }
      case CatchActivityCoverVariant.quizCards:
        for (var x = 16.0; x < size.width; x += 44) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, size.height * 0.34, 24, 18),
              const Radius.circular(CatchSpacing.micro3),
            ),
            paint,
          );
        }
      case CatchActivityCoverVariant.neonDots:
        for (var x = 16.0; x < size.width; x += 26) {
          for (var y = 18.0; y < size.height; y += 28) {
            if ((x + y).round().isEven) {
              canvas.drawCircle(Offset(x, y), 2, fill);
            }
          }
        }
      case CatchActivityCoverVariant.overlapCircles:
        for (var x = 28.0; x < size.width; x += 46) {
          canvas
            ..drawCircle(Offset(x, size.height * 0.46), 18, paint)
            ..drawCircle(Offset(x + 16, size.height * 0.46), 18, paint);
        }
      case CatchActivityCoverVariant.stampGrid:
        for (var x = 16.0; x < size.width; x += 28) {
          for (var y = 16.0; y < size.height; y += 28) {
            canvas.drawRect(
              Rect.fromCenter(
                center: Offset(x, y),
                width: CatchSpacing.micro3,
                height: CatchSpacing.micro3,
              ),
              fill,
            );
          }
        }
    }
  }

  @override
  bool shouldRepaint(covariant _CatchActivityPatternPainter oldDelegate) {
    return oldDelegate.pattern != pattern || oldDelegate.color != color;
  }
}
