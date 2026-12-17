import 'dart:math' as math;
import 'dart:ui';

import 'package:catch_ui/src/brand/catch_brand_reel_outlines.dart';
import 'package:flutter/foundation.dart';

/// Where the reel leaves the wordmark: still stacked as the launch screen
/// draws it, or joined on one line once the reel has played.
enum CatchBrandReelMode { stacked, joined }

/// Which lockup the reel draws: the wordmark alone, or with the Host product
/// line, as the Host icon sets it under the stack and the Host wordmark sets
/// it after the name.
enum CatchBrandReelVariant { wordmark, host }

/// The wordmark's two halves on a screen: each half's baseline start, at
/// [scale] pixels to a font unit, and the Host line's start and scale when
/// the lockup has one.
@immutable
class CatchBrandHalves {
  const CatchBrandHalves({
    required this.scale,
    required this.first,
    required this.second,
    this.hostLine,
    this.hostScale = 0,
  });

  final double scale;
  final Offset first;
  final Offset second;

  /// The Host line's baseline start, or null for the wordmark alone.
  final Offset? hostLine;

  /// Pixels to a font unit for the Host line.
  final double hostScale;

  /// The halves of a one-line wordmark whose baseline starts at [origin],
  /// with the Host line after it for [CatchBrandReelVariant.host].
  factory CatchBrandHalves.joinedAt(
    Offset origin,
    double scale, {
    CatchBrandReelVariant variant = CatchBrandReelVariant.wordmark,
  }) => CatchBrandHalves(
    scale: scale,
    first: origin,
    second: origin.translate(catchBrandReelJoinOffset * scale, 0),
    hostLine: variant == CatchBrandReelVariant.host
        ? origin.translate(catchBrandReelHostOffset * scale, 0)
        : null,
    hostScale: variant == CatchBrandReelVariant.host ? scale : 0,
  );

  static CatchBrandHalves lerp(
    CatchBrandHalves a,
    CatchBrandHalves b,
    double t,
  ) {
    final aHost = a.hostLine;
    final bHost = b.hostLine;
    return CatchBrandHalves(
      scale: lerpDouble(a.scale, b.scale, t)!,
      first: Offset.lerp(a.first, b.first, t)!,
      second: Offset.lerp(a.second, b.second, t)!,
      hostLine: aHost == null || bHost == null
          ? null
          : Offset.lerp(aHost, bHost, t),
      hostScale: lerpDouble(a.hostScale, b.hostScale, t)!,
    );
  }
}

/// Which line of the stack a word sits on.
enum CatchBrandReelPlacement { top, bottom }

/// One beat of the reel's script: the line that changes word.
@immutable
class CatchBrandReelBeat {
  const CatchBrandReelBeat(this.line);

  final CatchBrandReelPlacement line;
}

/// The launch reel: the wordmark's two stacked lines, each a strip of words
/// that never stops and never turns back. The top strip runs right, the
/// bottom strip left, and between them they spell one phrase at a time on
/// the seam after the first line's word:
///
/// out more, out tonight, out together, run together, dance together,
/// dance again, meet again, meet more, out more.
///
/// Speed does the timing: a strip slows almost to a stop while its word sits
/// on the seam and speeds through the gap to the next. Brightness does the
/// emphasis: a word lights as it nears the seam and dims as it leaves.
/// Every length is in font units (1000 to the em); [CatchBrandReelLayout] turns
/// them into pixels.
abstract final class CatchBrandReelScript {
  /// The top strip's words in the order they reach the seam.
  static final List<CatchBrandReelWord> top = [
    catchBrandReelStackTop,
    ...catchBrandReelTopWords,
    catchBrandReelStackTop,
  ];

  /// The bottom strip's words in the order they reach the seam.
  static final List<CatchBrandReelWord> bottom = [
    catchBrandReelStackBottom,
    ...catchBrandReelBottomWords,
    catchBrandReelStackBottom,
  ];

  /// Which line changes at each beat; the reel opens on the stack's own
  /// phrase and every beat after it is one word swapped.
  static const List<CatchBrandReelBeat> beats = [
    CatchBrandReelBeat(CatchBrandReelPlacement.bottom),
    CatchBrandReelBeat(CatchBrandReelPlacement.bottom),
    CatchBrandReelBeat(CatchBrandReelPlacement.top),
    CatchBrandReelBeat(CatchBrandReelPlacement.top),
    CatchBrandReelBeat(CatchBrandReelPlacement.bottom),
    CatchBrandReelBeat(CatchBrandReelPlacement.top),
    CatchBrandReelBeat(CatchBrandReelPlacement.bottom),
    CatchBrandReelBeat(CatchBrandReelPlacement.top),
  ];

  /// The phrases in the order the seam spells them.
  static List<String> get phrases {
    var t = 0;
    var b = 0;
    final out = ['${top[t].slug} ${bottom[b].slug}'];
    for (final beat in beats) {
      if (beat.line == CatchBrandReelPlacement.top) {
        t += 1;
      } else {
        b += 1;
      }
      out.add('${top[t].slug} ${bottom[b].slug}');
    }
    return out;
  }

  /// Space between neighbouring words on a strip.
  static const double stripGap = 560;

  /// Each strip's word positions on its own axis: for the top strip, the
  /// right edge of each word; for the bottom strip, the left edge. Moving the
  /// strip by minus a position puts that word on the seam.
  static final List<double> topSeats = _topSeats();
  static final List<double> bottomSeats = _bottomSeats();

  static List<double> _topSeats() {
    // Laid out right to left, so that moving on means moving right.
    final seats = List<double>.filled(top.length, 0);
    var x = 0.0;
    for (var i = top.length - 1; i >= 0; i -= 1) {
      seats[i] = x + top[i].width;
      x += top[i].width + stripGap;
    }
    return seats;
  }

  static List<double> _bottomSeats() {
    final seats = <double>[];
    var x = 0.0;
    for (final word in bottom) {
      seats.add(x);
      x += word.width + stripGap;
    }
    return seats;
  }

  /// From the seam to where a bottom-line word starts: the space the
  /// wordmark leaves between its two halves.
  static final double seamGap =
      catchBrandReelJoinOffset - catchBrandReelStackTop.width;
}

/// One instant of the reel.
@immutable
class CatchBrandReelFrame {
  const CatchBrandReelFrame({
    required this.topOffset,
    required this.bottomOffset,
    required this.topOpacity,
    required this.bottomOpacity,
    this.joinProgress = 0,
  });

  /// The splash: the stack as the launch screen draws it.
  static final splash = CatchBrandReelTimeline.frameAt(0);

  /// The end of the strips: the stack's own words back on the seam, the
  /// bottom one still a line down.
  static final settled = CatchBrandReelTimeline.frameAt(
    CatchBrandReelTimeline.durationMs.toDouble(),
  );

  /// The top strip's offset from the seam, in font units.
  final double topOffset;

  /// The bottom strip's offset from the seam, in font units.
  final double bottomOffset;

  /// Each top-strip word's opacity, in [CatchBrandReelScript.top] order.
  final List<double> topOpacity;

  /// Each bottom-strip word's opacity, in [CatchBrandReelScript.bottom] order.
  final List<double> bottomOpacity;

  /// 0 while the bottom line sits under the top; 1 once it has risen onto
  /// the top line beside it, the wordmark whole. It may overshoot 1 briefly.
  final double joinProgress;

  CatchBrandReelFrame withJoin(double progress) => CatchBrandReelFrame(
    topOffset: topOffset,
    bottomOffset: bottomOffset,
    topOpacity: topOpacity,
    bottomOpacity: bottomOpacity,
    joinProgress: progress,
  );
}

/// The reel's motion, worked out once to the millisecond.
abstract final class CatchBrandReelTimeline {
  /// How long each phrase stays lit on the seam.
  static const List<int> holdsMs = [
    520,
    340,
    440,
    300,
    420,
    320,
    460,
    360,
    560,
  ];

  /// How long each change between phrases takes.
  static const List<int> changesMs = [300, 380, 250, 340, 420, 270, 360, 440];

  /// Before the first sit, while the first phrase settles in.
  static const int leadMs = 300;

  /// After the last sit, while the other words fade away.
  static const int fadeMs = 350;

  /// How faint a word off the seam is.
  static const double dim = 0.22;

  /// The canvas was drawn at this many pixels to a font unit; its speeds and
  /// distances below are in its pixels.
  static const double _referenceScale = 0.044;

  // Strip speed while a word sits on the seam, in pixels a second, and the
  // swell of that speed within a sit.
  static const List<double> _drift = [34, 18, 28, 40, 22, 30, 26];
  static const List<double> _breath = [0.5, -0.3, 0.35, 0.6, -0.2, 0.4];

  // How early or late each change's burst of speed peaks.
  static const List<(double, double)> _shape = [
    (1.3, 2.8),
    (2.8, 1.3),
    (1.8, 1.8),
    (1.2, 3.2),
    (3.0, 1.5),
    (1.5, 2.4),
    (2.4, 1.6),
  ];

  // A word is fully lit within this distance of the seam and fades out over
  // the next.
  static const double _litWithin = 20 / _referenceScale;
  static const double _fadeOver = 54 / _referenceScale;

  static final _Plan _plan = _Plan.build();

  /// The reel from first movement to the last word fading, in milliseconds.
  static int get durationMs => _plan.end;

  /// When each phrase starts to sit on the seam, in milliseconds.
  static List<int> get phraseStartsMs => List.unmodifiable(_plan.starts);

  /// Where the bottom strip starts: its first word under the top line's
  /// word, left-aligned with it, as the stack is drawn.
  static double get bottomStart => _plan.bottomStart;

  static CatchBrandReelFrame frameAt(double ms) {
    final plan = _plan;
    final t = ms.clamp(0, plan.end.toDouble()).toDouble();
    final top = plan.top.at(t);
    final bottom = plan.bottom.at(t);
    final dimLevel = _dimAt(t, plan);
    double lit(double distance) {
      final x = ((distance.abs() - _litWithin) / _fadeOver).clamp(0.0, 1.0);
      final f = 1 - x * x * (3 - 2 * x);
      return dimLevel + (1 - dimLevel) * f;
    }

    final topSeats = CatchBrandReelScript.topSeats;
    final bottomSeats = CatchBrandReelScript.bottomSeats;
    return CatchBrandReelFrame(
      topOffset: top,
      bottomOffset: bottom,
      topOpacity: [
        for (var i = 0; i < topSeats.length; i += 1) lit(top + topSeats[i]),
      ],
      bottomOpacity: [
        for (var i = 0; i < bottomSeats.length; i += 1)
          lit(bottom - (i == 0 ? plan.bottomStart : -bottomSeats[i])),
      ],
    );
  }

  static double _dimAt(double t, _Plan plan) {
    if (t < 400) return dim * t / 400;
    final lastSitEnd = plan.ends.last;
    if (t > lastSitEnd) {
      return dim * math.max(0, 1 - (t - lastSitEnd) / fadeMs);
    }
    return dim;
  }
}

class _Plan {
  _Plan({
    required this.starts,
    required this.ends,
    required this.end,
    required this.bottomStart,
    required this.top,
    required this.bottom,
  });

  final List<int> starts;
  final List<int> ends;
  final int end;
  final double bottomStart;
  final _Path top;
  final _Path bottom;

  static _Plan build() {
    // Which word each strip has on the seam, phrase by phrase.
    final states = <(int, int)>[(0, 0)];
    for (final beat in CatchBrandReelScript.beats) {
      final (t, b) = states.last;
      states.add(
        beat.line == CatchBrandReelPlacement.top ? (t + 1, b) : (t, b + 1),
      );
    }
    final starts = <int>[];
    final ends = <int>[];
    var t = CatchBrandReelTimeline.leadMs;
    for (var k = 0; k < states.length; k += 1) {
      starts.add(t);
      ends.add(t + CatchBrandReelTimeline.holdsMs[k]);
      t =
          ends.last +
          (k < CatchBrandReelTimeline.changesMs.length
              ? CatchBrandReelTimeline.changesMs[k]
              : 0);
    }
    final end = ends.last + CatchBrandReelTimeline.fadeMs;

    final topTargets = [for (final s in CatchBrandReelScript.topSeats) -s];
    final bottomTargets = [
      for (final s in CatchBrandReelScript.bottomSeats) -s,
    ];
    // The bottom strip starts with its first word under the top line's,
    // left-aligned with it: the stack.
    final bottomStart =
        bottomTargets.first -
        CatchBrandReelScript.top.first.width -
        CatchBrandReelScript.seamGap;

    List<_Window> windows(int Function((int, int)) seat) {
      final out = <_Window>[];
      for (var i = 0; i < states.length; i += 1) {
        final j = seat(states[i]);
        if (out.isNotEmpty && out.last.seat == j) {
          out.last.end = ends[i];
        } else {
          out.add(_Window(j, starts[i], ends[i]));
        }
      }
      return out;
    }

    final top = _Path.build(
      targets: topTargets,
      windows: windows((s) => s.$1),
      direction: 1,
      seed: 0,
      fromStack: false,
      start: 0,
      end: end,
    );
    final bottom = _Path.build(
      targets: bottomTargets,
      windows: windows((s) => s.$2),
      direction: -1,
      seed: 3,
      fromStack: true,
      start: bottomStart,
      end: end,
    );
    return _Plan(
      starts: starts,
      ends: ends,
      end: end,
      bottomStart: bottomStart,
      top: top,
      bottom: bottom,
    );
  }
}

class _Window {
  _Window(this.seat, this.start, this.end);

  final int seat;
  final int start;
  int end;
}

/// One strip's offset at every millisecond.
class _Path {
  _Path(this._at);

  final Float64List _at;

  double at(double ms) {
    final i = ms.floor();
    if (i >= _at.length - 1) return _at.last;
    final f = ms - i;
    return _at[i] + (_at[i + 1] - _at[i]) * f;
  }

  static double _smooth(double u) => u * u * (3 - 2 * u);

  static _Path build({
    required List<double> targets,
    required List<_Window> windows,
    required int direction,
    required int seed,
    required bool fromStack,
    required double start,
    required int end,
  }) {
    const reference = CatchBrandReelTimeline._referenceScale;
    final drift = CatchBrandReelTimeline._drift;
    final breath = CatchBrandReelTimeline._breath;
    final shapes = CatchBrandReelTimeline._shape;
    final n = windows.length;
    final sits = <_Sit>[];
    for (var i = 0; i < n; i += 1) {
      final w = windows[i];
      final length = (w.end - w.start).toDouble();
      // Units a millisecond, capped so a sit drifts about 34 pixels at most.
      final base = drift[(i + seed) % drift.length] / 1000 / reference;
      final v = math.min(base, 34 / reference / length);
      final m = breath[(i + seed) % breath.length];
      final _SitKind kind;
      final double travel;
      if (i == n - 1) {
        kind = _SitKind.last;
        travel = v * length / 2;
      } else if (i == 0 && !fromStack) {
        kind = _SitKind.first;
        travel = v * length / 2;
      } else {
        kind = _SitKind.middle;
        travel = v * length * (1 + 2 * m / math.pi);
      }
      final target = targets[w.seat];
      final from = switch (kind) {
        _SitKind.first => target,
        _SitKind.last => target - direction * travel,
        _SitKind.middle => target - direction * travel / 2,
      };
      sits.add(
        _Sit(
          start: w.start,
          end: w.end,
          speed: v,
          swell: m,
          kind: kind,
          from: from,
          skip: i == 0 && fromStack,
        ),
      );
    }

    double speedIn(_Sit sit, double u) => switch (sit.kind) {
      _SitKind.first => sit.speed * _smooth(u),
      _SitKind.last => sit.speed * (1 - _smooth(u)),
      _SitKind.middle => sit.speed * (1 + sit.swell * math.sin(math.pi * u)),
    };

    final at = Float64List(end + 1);
    var p = fromStack ? start : sits.first.from;
    final t0 = fromStack ? 0 : sits.first.start;
    for (var t = 0; t <= t0; t += 1) {
      at[t] = p;
    }
    for (var i = 0; i < n; i += 1) {
      final sit = sits[i];
      double leaving;
      if (!sit.skip) {
        final a = sit.start;
        final b = sit.end;
        for (var t = a + 1; t <= b; t += 1) {
          final u = (t - 0.5 - a) / (b - a);
          p += direction * speedIn(sit, u);
          at[t] = p;
        }
        leaving = sit.speed;
      } else {
        leaving = 0;
      }
      if (i + 1 < n) {
        final next = sits[i + 1];
        final ta = sit.skip ? 0 : sit.end;
        final tb = next.start;
        final span = tb - ta;
        final distance = (next.from - p).abs();
        final (sa, sb) = shapes[(i + seed) % shapes.length];
        final bump = <double>[];
        final glide = <double>[];
        for (var t = 0; t < span; t += 1) {
          final u = (t + 0.5) / span;
          bump.add((math.pow(u, sa) * math.pow(1 - u, sb)).toDouble());
          glide.add(leaving + (next.speed - leaving) * _smooth(u));
        }
        final surge =
            (distance - glide.fold(0.0, (a, b) => a + b)) /
            bump.fold(0.0, (a, b) => a + b);
        final from = p;
        var travelled = 0.0;
        for (var t = 0; t < span; t += 1) {
          travelled += glide[t] + surge * bump[t];
          at[ta + t + 1] = from + direction * travelled;
        }
        p = next.from;
        at[tb] = p;
      }
    }
    for (var t = sits.last.end + 1; t <= end; t += 1) {
      at[t] = p;
    }
    return _Path(at);
  }
}

enum _SitKind { first, middle, last }

class _Sit {
  const _Sit({
    required this.start,
    required this.end,
    required this.speed,
    required this.swell,
    required this.kind,
    required this.from,
    required this.skip,
  });

  final int start;
  final int end;
  final double speed;
  final double swell;
  final _SitKind kind;
  final double from;
  final bool skip;
}

/// Where the reel sits on a screen.
///
/// The stack is centred on the screen as the launch screen centres it, so
/// the seam sits right of centre by the stack's own offset. The scale is the
/// launch screen's, or smaller where the widest phrase would not fit.
@immutable
class CatchBrandReelLayout {
  const CatchBrandReelLayout({
    required this.scale,
    required this.seamX,
    required this.baselineY,
  });

  factory CatchBrandReelLayout.forSize(
    Size size, {
    double? scale,
    CatchBrandReelVariant variant = CatchBrandReelVariant.wordmark,
  }) {
    final s = scale ?? fittedScale(size.width);
    final centre = size.center(Offset.zero);
    return CatchBrandReelLayout(
      scale: s,
      seamX: centre.dx + stackSeamOffset * s,
      baselineY: centre.dy - baselineAboveCentre(variant) * s,
    );
  }

  /// Pixels to a font unit on the launch screen: a 40pt line.
  static const double launchScale = 0.04;

  /// The least space kept between the widest phrase and a screen edge.
  static const double edge = 12;

  /// From the stack's centre to the seam, in font units: the stack is
  /// left-aligned on the top word, which ends at the seam.
  static final double stackSeamOffset =
      catchBrandReelStackTop.width - catchBrandReelStackBottom.width / 2;

  /// From the stack's centre up to the first baseline, in font units.
  static final double stackBaselineAboveCentre =
      (_stackInkTop + catchBrandReelStackLead + _stackInkBottom) / 2;

  /// From the lockup's centre up to the first baseline, in font units: the
  /// stack's, or with the Host line under it the whole block's.
  static double baselineAboveCentre(CatchBrandReelVariant variant) =>
      switch (variant) {
        CatchBrandReelVariant.wordmark => stackBaselineAboveCentre,
        CatchBrandReelVariant.host =>
          (_stackInkTop +
                  catchBrandReelStackLead +
                  catchBrandReelHostLead +
                  catchBrandReelHostInkBottom * catchBrandReelHostScale) /
              2,
      };

  // The ink above the first baseline (the t) and below the second.
  static const double _stackInkTop = -664.5;
  static const double _stackInkBottom = 12;

  /// The launch scale, or less where the widest bottom word would run off.
  static double fittedScale(double width) {
    final widestBottom = CatchBrandReelScript.bottom
        .map((w) => w.width)
        .reduce(math.max);
    final reach = stackSeamOffset + CatchBrandReelScript.seamGap + widestBottom;
    final fit = (width / 2 - edge) / reach;
    return math.min(launchScale, fit);
  }

  /// Pixels to a font unit.
  final double scale;

  /// The seam's x: the top word's right edge, the bottom word's left less
  /// the seam gap.
  final double seamX;

  /// The top line's baseline.
  final double baselineY;

  /// The second line's baseline.
  double get bottomBaselineY => baselineY + catchBrandReelStackLead * scale;

  /// The Host line's baseline under the stack.
  double get hostBaselineY => bottomBaselineY + catchBrandReelHostLead * scale;

  /// Where the wordmark's halves sit in [pose] on a screen of [size]: the
  /// stack at the launch screen's scale, or the joined wordmark where the
  /// reel ends; the Host line under the stack or after the joined wordmark
  /// for [CatchBrandReelVariant.host].
  static CatchBrandHalves halvesFor(
    Size size,
    CatchBrandReelMode pose, {
    CatchBrandReelVariant variant = CatchBrandReelVariant.wordmark,
  }) {
    final joined = pose == CatchBrandReelMode.joined;
    final layout = CatchBrandReelLayout.forSize(
      size,
      scale: joined ? null : launchScale,
      variant: variant,
    );
    final frame = joined
        ? CatchBrandReelFrame.settled
        : CatchBrandReelFrame.splash;
    final s = layout.scale;
    final top = joined ? CatchBrandReelScript.top.length - 1 : 0;
    final bottom = joined ? CatchBrandReelScript.bottom.length - 1 : 0;
    final topRight =
        layout.seamX +
        (frame.topOffset + CatchBrandReelScript.topSeats[top]) * s;
    final bottomLeft =
        layout.seamX +
        (CatchBrandReelScript.seamGap +
                frame.bottomOffset +
                CatchBrandReelScript.bottomSeats[bottom]) *
            s;
    final first = Offset(
      topRight - catchBrandReelStackTop.width * s,
      layout.baselineY,
    );
    final host = variant == CatchBrandReelVariant.host;
    return CatchBrandHalves(
      scale: s,
      first: first,
      second: Offset(
        bottomLeft,
        joined ? layout.baselineY : layout.bottomBaselineY,
      ),
      hostLine: !host
          ? null
          : joined
          ? first.translate(catchBrandReelHostOffset * s, 0)
          : Offset(first.dx, layout.hostBaselineY),
      hostScale: !host
          ? 0
          : joined
          ? s
          : s * catchBrandReelHostScale,
    );
  }
}
