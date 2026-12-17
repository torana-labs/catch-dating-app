import 'package:catch_dating_app/pages/start/onboarding_welcome_body.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Welcome reel handoff', () {
    testWidgets('does not replay after the consumer cold-start reel', (
      tester,
    ) async {
      final reporter = _WelcomeReelAnalyticsReporter();
      final container = createOnboardingTestContainer(
        appAnalytics: AppAnalytics(reporter: reporter, shouldCollect: true),
      );
      addTearDown(container.dispose);

      await pumpOnboardingPage(
        tester,
        container: container,
        child: const StartupAnimationScope(
          consumerWelcomeReelPlayed: true,
          child: OnboardingWelcomeBody(),
        ),
      );

      expect(
        find.widgetWithText(CatchButton, 'Continue with phone'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(CatchButton, 'See what\'s on'),
        findsOneWidget,
      );
      expect(
        reporter.events.single.parameters,
        containsPair(AnalyticsParameters.splashMotion, 'direct'),
      );
    });

    testWidgets('landed line sits on the launch mark baseline', (tester) async {
      tester.view.physicalSize = const Size(320, 630);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: WelcomeSceneLayout(
            frame: WelcomeReelFrame.landed,
            landingValue: 1,
            onContinue: () {},
            onExplore: () {},
          ),
        ),
      );

      const rowHeight = CatchWelcomeTokens.welcomeReelRowHeight;
      final lineRect = tester.getRect(find.byKey(WelcomeSceneLayout.lineKey));
      expect(lineRect.center.dy, closeTo(630 / 2, 0.1));
      expect(lineRect.height, rowHeight);

      // Lead verb sits exactly one row above the line.
      final leadRect = tester.getRect(find.byKey(WelcomeSceneLayout.leadKey));
      expect(leadRect.bottom, closeTo(lineRect.top, 0.1));

      final lineText = find.descendant(
        of: find.byKey(WelcomeSceneLayout.lineKey),
        matching: find.byKey(CatchWelcomeText.textKey),
      );
      final text = tester.widget<Text>(lineText);
      final span = text.textSpan! as TextSpan;
      expect(span.toPlainText(), 'out more.');
      expect(
        (span.children!.last as TextSpan).style!.color,
        CatchWelcomeColors.wordmarkBlank,
      );
      expect(text.maxLines, 1);
      expect(
        text.style!.fontVariations,
        contains(const FontVariation('wdth', CatchFonts.archivoWidth)),
      );
      expect(text.style!.fontSize, CatchWelcomeTokens.welcomeLineFontSize);

      // The row's baseline matches the launch mark: welcomeLineBaselineBelowCenter
      // under the screen's centre.
      final baseline = tester.widget<Baseline>(
        find.ancestor(of: lineText, matching: find.byType(Baseline)),
      );
      expect(
        tester.getTopLeft(find.byWidget(baseline)).dy + baseline.baseline,
        closeTo(
          630 / 2 + CatchWelcomeTokens.welcomeLineBaselineBelowCenter,
          0.1,
        ),
      );

      expect(
        tester
            .getBottomLeft(find.widgetWithText(CatchButton, 'See what\'s on'))
            .dy,
        closeTo(630 - CatchWelcomeTokens.welcomeButtonsBottom, 0.1),
      );
    });

    testWidgets('rolling reel keeps the line centred and clipped to one row', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final progress in <double>[0, 0.12, 0.42, 0.73, 0.98]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: WelcomeSceneLayout(
              key: ValueKey<double>(progress),
              frame: WelcomeReelTimeline.frameAtProgress(progress),
              landingValue: 0,
              onContinue: () {},
              onExplore: () {},
            ),
          ),
        );

        expect(
          tester.getCenter(find.byKey(WelcomeSceneLayout.lineKey)).dy,
          closeTo(852 / 2, 0.1),
        );
        expect(
          find.descendant(
            of: find.byKey(WelcomeSceneLayout.lineKey),
            matching: find.byType(ClipRect),
          ),
          findsOneWidget,
        );
        // Actions arrive only after the reel lands.
        expect(find.byType(CatchButton), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    test('timeline holds on the mark, blinks once, then lands', () {
      final start = WelcomeReelTimeline.frameAt(Duration.zero);
      expect(start.position, 0);
      expect(start.leadOpacity, 0);
      expect(start.cursorVisible, isTrue);

      final blink = WelcomeReelTimeline.frameAt(
        CatchMotion.welcomeCursorOff + const Duration(milliseconds: 10),
      );
      expect(blink.cursorVisible, isFalse);
      expect(blink.position, 0);

      final end = WelcomeReelTimeline.frameAt(WelcomeReelTimeline.duration);
      expect(end.position, welcomeLandingRow);
      expect(end.isLanded, isTrue);
      expect(end.leadOpacity, 1);

      var previous = 0.0;
      for (
        var ms = 0;
        ms <= WelcomeReelTimeline.duration.inMilliseconds;
        ms += 16
      ) {
        final frame = WelcomeReelTimeline.frameAt(Duration(milliseconds: ms));
        expect(frame.position, greaterThanOrEqualTo(previous));
        previous = frame.position;
      }

      expect(
        WelcomeReelTimeline.duration.inMilliseconds,
        inInclusiveRange(3000, 4200),
      );
    });

    testWidgets('every reel line lays out at supported widths and large text', (
      tester,
    ) async {
      const widths = <double>[320, 375, 393, 430];
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final width in widths) {
        tester.view.physicalSize = Size(width, 700);
        tester.view.devicePixelRatio = 1;
        for (var row = 1; row <= welcomeLandingRow; row += 1) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 700),
                  textScaler: const TextScaler.linear(2),
                ),
                child: WelcomeSceneLayout(
                  frame: WelcomeReelFrame(
                    position: row.toDouble(),
                    leadOpacity: 1,
                    cursorVisible: true,
                  ),
                  landingValue: 0,
                  showLandingContent: false,
                  onContinue: () {},
                  onExplore: () {},
                ),
              ),
            ),
          );
          // Test fonts draw every glyph one em wide, so real fit is proved by
          // the captures; here the line must lay out without errors and keep
          // the capped scale.
          final text = tester.widget<Text>(
            find.descendant(
              of: find.byKey(WelcomeSceneLayout.lineKey),
              matching: find.byKey(CatchWelcomeText.textKey),
            ),
          );
          expect(
            text.textScaler!.scale(1),
            CatchWelcomeTokens.welcomeReelMaxTextScale,
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}

final class _WelcomeReelAnalyticsEvent {
  const _WelcomeReelAnalyticsEvent(this.name, this.parameters);

  final String name;
  final Map<String, Object>? parameters;
}

final class _WelcomeReelAnalyticsReporter implements AnalyticsReporter {
  final events = <_WelcomeReelAnalyticsEvent>[];

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    events.add(_WelcomeReelAnalyticsEvent(name, parameters));
  }

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {}

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}
