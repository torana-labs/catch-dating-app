import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/brand/catch_brand_reel_outlines.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CatchBrandReelTimeline', () {
    test('runs the canvas script: nine phrases in about seven seconds', () {
      expect(_phrases(), [
        'out more',
        'out tonight',
        'out together',
        'run together',
        'dance together',
        'dance again',
        'meet again',
        'meet more',
        'out more',
      ]);
      expect(CatchBrandReelTimeline.durationMs, 7130);
    });

    test('matches the canvas prototype the owner approved', () {
      // Strip offsets in font units, sampled from the canvas's own maths.
      const samples = <(int, double, double)>[
        (1000, -10811.890894, -3038.267307),
        (2500, -8960.989801, -7227.626755),
        (4000, -6835.585056, -11954.830080),
        (5500, -3658.257305, -15366.438259),
      ];
      for (final (ms, top, bottom) in samples) {
        final frame = CatchBrandReelTimeline.frameAt(ms.toDouble());
        expect(frame.topOffset, closeTo(top, 0.01), reason: '$ms ms');
        expect(frame.bottomOffset, closeTo(bottom, 0.01), reason: '$ms ms');
      }
    });

    test('never turns back: the top runs right, the bottom left', () {
      var top = double.negativeInfinity;
      var bottom = double.infinity;
      for (var ms = 0; ms <= CatchBrandReelTimeline.durationMs; ms += 5) {
        final frame = CatchBrandReelTimeline.frameAt(ms.toDouble());
        expect(frame.topOffset, greaterThanOrEqualTo(top - 1e-9));
        expect(frame.bottomOffset, lessThanOrEqualTo(bottom + 1e-9));
        top = frame.topOffset;
        bottom = frame.bottomOffset;
      }
    });

    test('lights each phrase on the seam while it sits there', () {
      final starts = _phraseStartsMs();
      var t = 0;
      var b = 0;
      for (var k = 0; k < starts.length; k += 1) {
        if (k > 0) {
          if (CatchBrandReelScript.beats[k - 1].line ==
              CatchBrandReelPlacement.top) {
            t += 1;
          } else {
            b += 1;
          }
        }
        final mid = starts[k] + CatchBrandReelTimeline.holdsMs[k] / 2;
        final frame = CatchBrandReelTimeline.frameAt(mid);
        expect(frame.topOpacity[t], greaterThan(0.95), reason: 'phrase $k');
        // The first phrase is the stack itself: more slides away from under
        // out at once, so only the phrases after it light the bottom line.
        if (k > 0) {
          expect(
            frame.bottomOpacity[b],
            greaterThan(0.95),
            reason: 'phrase $k',
          );
        }
        for (var i = 0; i < frame.topOpacity.length; i += 1) {
          if (i != t) expect(frame.topOpacity[i], lessThan(0.5));
        }
      }
    });

    test('opens and ends on the stack alone', () {
      final splash = CatchBrandReelFrame.splash;
      expect(splash.topOpacity.first, 1);
      expect(splash.bottomOpacity.first, 1);
      expect(splash.topOpacity.skip(1), everyElement(0));
      expect(splash.bottomOpacity.skip(1), everyElement(0));

      final settled = CatchBrandReelFrame.settled;
      expect(settled.topOpacity.last, 1);
      expect(settled.bottomOpacity.last, 1);
      expect(
        settled.topOffset,
        closeTo(-CatchBrandReelScript.topSeats.last, 1e-6),
      );
      expect(
        settled.bottomOffset,
        closeTo(-CatchBrandReelScript.bottomSeats.last, 1e-6),
      );
    });
  });

  group('CatchBrandReelLayout', () {
    test('centres the stack and keeps the widest phrase on screen', () {
      const size = Size(390, 844);
      final halves = CatchBrandReelLayout.halvesFor(
        size,
        CatchBrandReelMode.stacked,
      );
      expect(halves.scale, CatchBrandReelLayout.launchScale);
      // The stack is left-aligned and centred on its wider, second line.
      expect(halves.first.dx, halves.second.dx);
      final secondWidth = catchBrandReelStackBottom.width * halves.scale;
      expect(halves.second.dx + secondWidth / 2, closeTo(size.width / 2, 1e-6));

      for (final width in [320.0, 360.0, 390.0, 430.0, 1024.0]) {
        final layout = CatchBrandReelLayout.forSize(Size(width, 800));
        final widest = CatchBrandReelScript.bottom
            .map((w) => w.width)
            .reduce((a, b) => a > b ? a : b);
        final right =
            layout.seamX +
            (CatchBrandReelScript.seamGap + widest) * layout.scale;
        expect(
          right,
          lessThanOrEqualTo(width - CatchBrandReelLayout.edge + 1e-6),
        );
      }
    });

    test('joins the halves as the one-line wordmark sets them', () {
      final halves = CatchBrandReelLayout.halvesFor(
        const Size(390, 844),
        CatchBrandReelMode.joined,
      );
      expect(halves.first.dy, halves.second.dy);
      expect(
        halves.second.dx - halves.first.dx,
        closeTo(catchBrandReelJoinOffset * halves.scale, 1e-6),
      );
    });
  });

  group('CatchBrandReelVariant.host', () {
    const size = Size(393, 852);

    test('sets the Host line under the stack as the Host icon does', () {
      final halves = CatchBrandReelLayout.halvesFor(
        size,
        CatchBrandReelMode.stacked,
        variant: CatchBrandReelVariant.host,
      );
      const s = CatchBrandReelLayout.launchScale;
      expect(halves.hostLine!.dx, closeTo(halves.first.dx, 1e-9));
      expect(halves.hostLine!.dy, closeTo(halves.second.dy + 500 * s, 1e-9));
      expect(halves.hostScale, closeTo(s * 0.6, 1e-12));
    });

    test('centres the whole lockup, stack and Host line, on the screen', () {
      final halves = CatchBrandReelLayout.halvesFor(
        size,
        CatchBrandReelMode.stacked,
        variant: CatchBrandReelVariant.host,
      );
      const s = CatchBrandReelLayout.launchScale;
      final inkTop = halves.first.dy - 664.5 * s;
      final inkBottom =
          halves.hostLine!.dy + catchBrandReelHostInkBottom * halves.hostScale;
      expect((inkTop + inkBottom) / 2, closeTo(size.height / 2, 1e-9));
      // The stack keeps its own horizontal place.
      final alone = CatchBrandReelLayout.halvesFor(
        size,
        CatchBrandReelMode.stacked,
      );
      expect(halves.first.dx, closeTo(alone.first.dx, 1e-9));
      expect(alone.hostLine, isNull);
    });

    test('lands the Host line after the wordmark, a word space on', () {
      final joined = CatchBrandHalves.joinedAt(
        const Offset(24, 80),
        0.04,
        variant: CatchBrandReelVariant.host,
      );
      expect(joined.hostLine!.dx, closeTo(24 + 4202.4 * 0.04, 1e-9));
      expect(joined.hostLine!.dy, 80);
      expect(joined.hostScale, 0.04);
      final halfway = CatchBrandHalves.lerp(
        CatchBrandReelLayout.halvesFor(
          size,
          CatchBrandReelMode.stacked,
          variant: CatchBrandReelVariant.host,
        ),
        joined,
        1,
      );
      expect(halfway.hostLine, joined.hostLine);
      expect(halfway.hostScale, closeTo(0.04, 1e-12));
    });
  });

  testWidgets('CatchBrandReel paints a frame and a handover', (tester) async {
    await tester.pumpWidget(
      CatchBrandReel(frame: CatchBrandReelTimeline.frameAt(2500)),
    );
    expect(find.byType(CatchBrandReel), findsOneWidget);
    await tester.pumpWidget(
      const CatchBrandReel.handover(
        from: CatchBrandReelMode.joined,
        landing: CatchBrandLanding(
          origin: Offset(24, 80),
          scale: 0.03,
          color: Color(0xFF141114),
        ),
        progress: 0.5,
        ground: 0.5,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      CatchBrandReel(
        frame: CatchBrandReelFrame.splash,
        scaleBlend: 0,
        variant: CatchBrandReelVariant.host,
      ),
    );
    await tester.pumpWidget(
      CatchBrandReel.handoverAt(
        from: CatchBrandReelMode.stacked,
        variant: CatchBrandReelVariant.host,
        landing: const CatchBrandLanding(
          origin: Offset(24, 80),
          scale: 0.03,
          color: Color(0xFF141114),
          hostColor: Color(0xFFB5451F),
        ),
        t: 0.5,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}

/// Each phrase as the seam spells it: the reel's words, one swapped a beat.
List<String> _phrases() {
  const top = ['out', 'run', 'dance', 'meet', 'out'];
  const bottom = ['more', 'tonight', 'together', 'again', 'more'];
  var t = 0;
  var b = 0;
  return [
    '${top[t]} ${bottom[b]}',
    for (final beat in CatchBrandReelScript.beats)
      if (beat.line == CatchBrandReelPlacement.top)
        '${top[++t]} ${bottom[b]}'
      else
        '${top[t]} ${bottom[++b]}',
  ];
}

/// When each phrase comes to rest: after the lead, every earlier hold and
/// every earlier change.
List<int> _phraseStartsMs() {
  var at = CatchBrandReelTimeline.leadMs;
  return [
    for (final (k, hold) in CatchBrandReelTimeline.holdsMs.indexed)
      () {
        final start = at;
        at += hold;
        if (k < CatchBrandReelTimeline.changesMs.length) {
          at += CatchBrandReelTimeline.changesMs[k];
        }
        return start;
      }(),
  ];
}
