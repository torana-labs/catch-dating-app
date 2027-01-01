// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/patterns/catch_screen_title_scope.dart';
import 'package:flutter/widgets.dart';

/// The page fading into its own ground under a bar's floating pieces, so
/// nothing is read behind them. It starts once something has scrolled there,
/// or over a hero once the hero has gone.
///
/// It paints a little past the bar and takes no taps. With high contrast it is
/// solid to the bar's end.
class CatchTopBarFadeSurface extends StatelessWidget {
  const CatchTopBarFadeSurface({
    super.key,
    required this.collapse,
    this.overHero = false,
    this.always = false,
    this.overlap = CatchTopBarTokens.fadeOverlap,
  });

  final CatchScreenCollapse collapse;
  final bool overHero;

  /// Whether it shows from the start, under a bar that holds text.
  final bool always;

  /// How much of the bar the fade runs over; the rest above it is solid.
  final double overlap;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _FadePainter(
      collapse: collapse,
      ground: CatchTokens.of(context).ground,
      overHero: overHero,
      always: always,
      overlap: overlap,
      solid: MediaQuery.highContrastOf(context),
    ),
    child: const SizedBox.expand(),
  );
}

class _FadePainter extends CustomPainter {
  _FadePainter({
    required this.collapse,
    required this.ground,
    required this.overHero,
    required this.always,
    required this.overlap,
    required this.solid,
  }) : super(repaint: collapse);

  final CatchScreenCollapse collapse;
  final Color ground;
  final bool overHero;
  final bool always;
  final double overlap;
  final bool solid;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = always
        ? 1.0
        : overHero
        ? collapse.offHero
        : collapse.ground;
    if (shown == 0) return;
    final color = ground.withValues(alpha: ground.a * shown);
    final height = size.height + (solid ? 0 : CatchTopBarTokens.fadeTail);
    final area = Rect.fromLTWH(0, 0, size.width, height);
    final paint = Paint()..color = color;
    if (!solid) {
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color,
          color,
          ground.withValues(alpha: CatchOpacity.none),
        ],
        stops: [0, ((size.height - overlap) / height).clamp(0, 1), 1],
      ).createShader(area);
    }
    canvas.drawRect(area, paint);
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_FadePainter old) =>
      collapse != old.collapse ||
      ground != old.ground ||
      overHero != old.overHero ||
      always != old.always ||
      overlap != old.overlap ||
      solid != old.solid;
}
