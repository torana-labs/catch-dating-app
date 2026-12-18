import 'package:catch_dating_app/pages/frame/brand_handoff_overlay.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('folds the wordmark into the header, then shows the header\'s', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff()..begin(CatchBrandReelMode.joined);
    await tester.pumpWidget(_app(handoff, withHeader: true));

    // In flight: the reel is drawn over the app and the header's own
    // wordmark waits.
    expect(find.byType(CatchBrandReel), findsOneWidget);
    expect(_headerVisible(tester), isFalse);

    // The header holds still, so the fold starts within a few frames.
    await _frames(tester, _settling);
    final reel = tester.widget<CatchBrandReel>(find.byType(CatchBrandReel));
    expect(reel.landing, isNotNull);
    expect(reel.landing!.color, CatchTokens.light.ink);

    await _frames(tester, CatchMotion.launchHandoverFold);
    expect(handoff.inFlight, isFalse);
    expect(find.byType(CatchBrandReel), findsNothing);
    expect(_headerVisible(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lands on the header wordmark\'s baseline and scale', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff()..begin(CatchBrandReelMode.stacked);
    await tester.pumpWidget(_app(handoff, withHeader: true));
    await _frames(tester, _settling);

    final landing = tester
        .widget<CatchBrandReel>(find.byType(CatchBrandReel))
        .landing!;
    final header = tester.getRect(find.byType(CatchWordmark));
    expect(landing.origin.dx, closeTo(header.left, 0.01));
    expect(
      landing.scale,
      closeTo(_headerFontSize / 1000, 1e-6),
      reason: 'the landing scale is the header wordmark\'s font units',
    );
  });

  testWidgets('fades out when the first screen has no header', (tester) async {
    final handoff = StartupBrandHandoff()..begin(CatchBrandReelMode.stacked);
    await tester.pumpWidget(_app(handoff, withHeader: false));

    await _frames(tester, CatchMotion.launchHandoverTargetWait);
    expect(
      tester.widget<CatchBrandReel>(find.byType(CatchBrandReel)).landing,
      isNull,
    );
    await _frames(tester, CatchMotion.launchHandoverFade);
    expect(handoff.inFlight, isFalse);
    expect(find.byType(CatchBrandReel), findsNothing);
  });

  testWidgets('steps aside at its cap whatever the handover is doing', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff()..begin(CatchBrandReelMode.joined);
    await tester.pumpWidget(
      _app(handoff, withHeader: true, cap: const Duration(milliseconds: 40)),
    );
    expect(find.byType(CatchBrandReel), findsOneWidget);

    await _frames(tester, const Duration(milliseconds: 48));
    expect(handoff.inFlight, isFalse);
    expect(find.byType(CatchBrandReel), findsNothing);
    expect(_headerVisible(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('steps aside at once when nothing was handed over', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff();
    await tester.pumpWidget(_app(handoff, withHeader: true));
    expect(find.byType(CatchBrandReel), findsNothing);
    expect(_headerVisible(tester), isTrue);
  });
}

const _headerFontSize = 40.0;

/// A few frames: long enough for a still header to count as settled.
const _settling = Duration(milliseconds: 80);

Widget _app(
  StartupBrandHandoff handoff, {
  required bool withHeader,
  Duration cap = CatchMotion.launchHandoverCap,
}) {
  return StartupAnimationScope(
    handoff: handoff,
    child: BrandHandoffOverlay(
      handoff: handoff,
      cap: cap,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(CatchSpacing.s5),
              child: withHeader
                  ? Builder(
                      builder: (context) => StartupBrandTarget(
                        color: CatchTokens.of(context).ink,
                        child: const CatchWordmark(
                          label: 'Lantern',
                          fontSize: _headerFontSize,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  );
}

bool _headerVisible(WidgetTester tester) => tester
    .widget<Visibility>(
      find.ancestor(
        of: find.byType(CatchWordmark),
        matching: find.byType(Visibility),
      ),
    )
    .visible;

/// Pumps real frames, so the overlay's per-frame checks run.
Future<void> _frames(WidgetTester tester, Duration span) async {
  const frame = Duration(milliseconds: 16);
  for (var t = Duration.zero; t <= span; t += frame) {
    await pumpFeatureUiFor(tester, frame);
  }
}
