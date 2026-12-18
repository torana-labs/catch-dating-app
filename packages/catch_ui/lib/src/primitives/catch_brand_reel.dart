import 'dart:ui' as ui;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/brand/catch_brand_reel_motion.dart';
import 'package:catch_ui/src/brand/catch_brand_reel_outlines.dart';
import 'package:catch_ui/src/brand/catch_outline_path.dart';
import 'package:flutter/widgets.dart';

/// The launch reel, edge to edge on night ink whatever the theme, as the
/// launch screen is.
///
/// [CatchBrandReel.new] draws one frame of the reel: the wordmark's two
/// stacked lines as strips of words ([CatchBrandReelTimeline]), at the launch
/// screen's scale ([scaleBlend] 0), the scale that fits the widest phrase
/// (1), or between. [CatchBrandReel.handover] draws the wordmark leaving a
/// [CatchBrandReelMode] for a [landing] such as a sign-in header's wordmark,
/// over a ground that clears as [ground] falls to 0.
///
/// [variant] [CatchBrandReelVariant.host] adds the Host product line: under
/// the stack in the Host icon's coral, as the Host launch screen sets it,
/// and after the wordmark on its line once landed, as the Host wordmark
/// sets it. The reel itself plays the wordmark alone.
class CatchBrandReel extends StatelessWidget {
  const CatchBrandReel({
    super.key,
    required CatchBrandReelFrame this.frame,
    this.scaleBlend = 1,
    this.variant = CatchBrandReelVariant.wordmark,
    this.onTap,
  }) : from = null,
       landing = null,
       progress = 0,
       ground = 1,
       opacity = 1;

  const CatchBrandReel.handover({
    super.key,
    required CatchBrandReelMode this.from,
    this.variant = CatchBrandReelVariant.wordmark,
    this.landing,
    this.progress = 0,
    this.ground = 1,
    this.opacity = 1,
  }) : frame = null,
       scaleBlend = 1,
       onTap = null;

  /// The handover [t] of the way through: folding into [landing] over
  /// [CatchMotion.launchHandoverFold] while the ground clears over
  /// [CatchMotion.launchHandoverClear], or, without a landing, fading out
  /// over [CatchMotion.launchHandoverFade].
  factory CatchBrandReel.handoverAt({
    Key? key,
    required CatchBrandReelMode from,
    CatchBrandReelVariant variant = CatchBrandReelVariant.wordmark,
    CatchBrandLanding? landing,
    required double t,
  }) {
    if (landing == null) {
      return CatchBrandReel.handover(
        key: key,
        from: from,
        variant: variant,
        ground: 1 - t,
        opacity: 1 - t,
      );
    }
    final clearShare =
        CatchMotion.launchHandoverClear.inMicroseconds /
        CatchMotion.launchHandoverFold.inMicroseconds;
    return CatchBrandReel.handover(
      key: key,
      from: from,
      variant: variant,
      landing: landing,
      progress: CatchMotion.launchHandoverFoldCurve.transform(t),
      ground: 1 - CatchMotion.easeCurve.transform((t / clearShare).clamp(0, 1)),
    );
  }

  /// The frame [CatchBrandReel.new] draws.
  final CatchBrandReelFrame? frame;

  /// 0 for the launch screen's scale, 1 for the scale that fits the widest
  /// phrase on this width.
  final double scaleBlend;

  /// The wordmark alone, or with the Host product line.
  final CatchBrandReelVariant variant;

  /// Where [CatchBrandReel.handover] starts.
  final CatchBrandReelMode? from;

  /// Where the handover lands; it stays at [from] without one.
  final CatchBrandLanding? landing;

  /// How far the wordmark has gone from [from] to [landing], eased.
  final double progress;

  /// The night ground's opacity.
  final double ground;

  /// The wordmark's opacity.
  final double opacity;

  /// Called when the reel is tapped, as to skip it.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reel = LayoutBuilder(
      builder: (context, constraints) => CustomPaint(
        size: constraints.biggest,
        painter: _BrandReelPainter(
          frame: frame,
          scaleBlend: scaleBlend,
          variant: variant,
          from: from,
          landing: landing,
          progress: progress,
          ground: ground,
          opacity: opacity,
        ),
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) return reel;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: reel,
    );
  }
}

/// Where a handover lands: a one-line wordmark's baseline start, in the
/// handover's own coordinates, its scale in pixels to a font unit, its
/// colour, and the colour of a Host line after it.
@immutable
class CatchBrandLanding {
  const CatchBrandLanding({
    required this.origin,
    required this.scale,
    required this.color,
    this.hostColor,
  });

  /// The landing for a [CatchWordmark]'s box at [rect], whose baseline is
  /// [baseline] below its top.
  factory CatchBrandLanding.forWordmark({
    required Rect rect,
    required double baseline,
    required Color color,
    Color? hostColor,
  }) => CatchBrandLanding(
    origin: Offset(rect.left, rect.top + baseline),
    scale: baseline / catchBrandReelLineAscent,
    color: color,
    hostColor: hostColor,
  );

  final Offset origin;
  final double scale;
  final Color color;

  /// The Host line's colour where it lands, [color] when null.
  final Color? hostColor;

  @override
  bool operator ==(Object other) =>
      other is CatchBrandLanding &&
      other.origin == origin &&
      other.scale == scale &&
      other.color == color &&
      other.hostColor == hostColor;

  @override
  int get hashCode => Object.hash(origin, scale, color, hostColor);
}

/// The reel's colours: night, as the launch screen is.
abstract final class _Night {
  static const CatchTokens _tokens = CatchTokens.dark;

  static Color get ground => _tokens.ground;
  static Color get words => _tokens.ink;

  /// The Host line, in the Host icon's coral.
  static Color get hostLine => _tokens.deepCoral;

  /// A top-line word that names a format takes its colour.
  static Color tintFor(CatchBrandReelWord word) => switch (word.slug) {
    'run' => _tokens.formatRun,
    'dance' => _tokens.formatNightsOut,
    'meet' => _tokens.indigo,
    _ => words,
  };
}

class _BrandReelPainter extends CustomPainter {
  _BrandReelPainter({
    required this.frame,
    required this.scaleBlend,
    required this.variant,
    required this.from,
    required this.landing,
    required this.progress,
    required this.ground,
    required this.opacity,
  });

  final CatchBrandReelFrame? frame;
  final double scaleBlend;
  final CatchBrandReelVariant variant;
  final CatchBrandReelMode? from;
  final CatchBrandLanding? landing;
  final double progress;
  final double ground;
  final double opacity;

  static final Map<String, ui.Path> _paths = {};

  static ui.Path _pathFor(CatchBrandReelWord word) =>
      _paths.putIfAbsent(word.slug, () => parseCatchOutline(word.path));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    if (ground > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = _Night.ground.withValues(alpha: ground),
      );
    }
    final frame = this.frame;
    if (frame != null) {
      _paintFrame(canvas, size, frame);
      return;
    }
    final from = this.from;
    if (from == null || opacity <= 0) return;
    var halves = CatchBrandReelLayout.halvesFor(size, from, variant: variant);
    var color = _Night.words;
    var hostColor = _Night.hostLine;
    final landing = this.landing;
    if (landing != null) {
      halves = CatchBrandHalves.lerp(
        halves,
        CatchBrandHalves.joinedAt(
          landing.origin,
          landing.scale,
          variant: variant,
        ),
        progress,
      );
      color = Color.lerp(color, landing.color, progress)!;
      hostColor = Color.lerp(
        hostColor,
        landing.hostColor ?? landing.color,
        progress,
      )!;
    }
    color = color.withValues(alpha: color.a * opacity);
    _draw(canvas, catchBrandReelStackTop, halves.first, halves.scale, color);
    _draw(
      canvas,
      catchBrandReelStackBottom,
      halves.second,
      halves.scale,
      color,
    );
    final hostLine = halves.hostLine;
    if (hostLine != null) {
      _draw(
        canvas,
        catchBrandReelHostLine,
        hostLine,
        halves.hostScale,
        hostColor.withValues(alpha: hostColor.a * opacity),
      );
    }
  }

  void _paintFrame(Canvas canvas, Size size, CatchBrandReelFrame frame) {
    final launch = CatchBrandReelLayout.launchScale;
    final fitted = CatchBrandReelLayout.fittedScale(size.width);
    final layout = CatchBrandReelLayout.forSize(
      size,
      scale: ui.lerpDouble(launch, fitted, scaleBlend),
      variant: variant,
    );
    final s = layout.scale;
    // The Host line stays under the stack, leaving as the lines join.
    final hostAlpha = 1 - frame.joinProgress;
    if (variant == CatchBrandReelVariant.host && hostAlpha > 0.004) {
      _draw(
        canvas,
        catchBrandReelHostLine,
        Offset(
          layout.seamX - catchBrandReelStackTop.width * s,
          layout.hostBaselineY,
        ),
        s * catchBrandReelHostScale,
        _Night.hostLine.withValues(alpha: hostAlpha),
      );
    }
    final top = CatchBrandReelScript.top;
    for (var i = 0; i < top.length; i += 1) {
      final alpha = frame.topOpacity[i];
      if (alpha <= 0.004) continue;
      final word = top[i];
      final right =
          layout.seamX +
          (frame.topOffset + CatchBrandReelScript.topSeats[i]) * s;
      _draw(
        canvas,
        word,
        Offset(right - word.width * s, layout.baselineY),
        s,
        _Night.tintFor(word).withValues(alpha: alpha),
      );
    }
    final bottomBaseline = ui.lerpDouble(
      layout.bottomBaselineY,
      layout.baselineY,
      frame.joinProgress,
    )!;
    final bottom = CatchBrandReelScript.bottom;
    for (var j = 0; j < bottom.length; j += 1) {
      final alpha = frame.bottomOpacity[j];
      if (alpha <= 0.004) continue;
      final left =
          layout.seamX +
          (CatchBrandReelScript.seamGap +
                  frame.bottomOffset +
                  CatchBrandReelScript.bottomSeats[j]) *
              s;
      _draw(
        canvas,
        bottom[j],
        Offset(left, bottomBaseline),
        s,
        _Night.words.withValues(alpha: alpha),
      );
    }
  }

  void _draw(
    Canvas canvas,
    CatchBrandReelWord word,
    Offset origin,
    double scale,
    Color color,
  ) {
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(scale)
      ..drawPath(
        _pathFor(word),
        Paint()
          ..color = color
          ..isAntiAlias = true,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BrandReelPainter oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.scaleBlend != scaleBlend ||
      oldDelegate.variant != variant ||
      oldDelegate.from != from ||
      oldDelegate.landing != landing ||
      oldDelegate.progress != progress ||
      oldDelegate.ground != ground ||
      oldDelegate.opacity != opacity;
}
