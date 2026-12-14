import 'dart:async';

import 'package:catch_dating_app/pages/frame/app_bootstrap.dart';
import 'package:catch_dating_app/pages/frame/consumer_bootstrap.dart';
import 'package:catch_dating_app/pages/start/onboarding_welcome_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('animated bootstrap is consumer mobile only', () {
    expect(
      usesAnimatedConsumerBootstrap(
        appRole: AppRole.consumer,
        isWeb: false,
        platform: TargetPlatform.iOS,
      ),
      isTrue,
    );
    expect(
      usesAnimatedConsumerBootstrap(
        appRole: AppRole.consumer,
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      isTrue,
    );
    expect(
      usesAnimatedConsumerBootstrap(
        appRole: AppRole.host,
        isWeb: false,
        platform: TargetPlatform.iOS,
      ),
      isFalse,
    );
    expect(
      usesAnimatedConsumerBootstrap(
        appRole: AppRole.consumer,
        isWeb: true,
        platform: TargetPlatform.iOS,
      ),
      isFalse,
    );
    expect(
      usesAnimatedConsumerBootstrap(
        appRole: AppRole.consumer,
        isWeb: false,
        platform: TargetPlatform.macOS,
      ),
      isFalse,
    );
  });

  testWidgets('initialized app waits for both startup work and the reel', (
    tester,
  ) async {
    var nativeHandoffs = 0;

    await tester.pumpWidget(
      CatchConsumerBootstrap(
        initialize: () async {},
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () => nativeHandoffs += 1,
        prepareFirstFrame: _prepareFirstFrame,
      ),
    );

    expect(find.text('Initialized app'), findsNothing);
    expect(find.byKey(CatchConsumerBootstrap.bootKey), findsOneWidget);

    await tester.tap(find.byKey(CatchConsumerBootScreen.tapTargetKey));
    await _pumpConsumerBootstrap(tester);

    expect(find.text('Initialized app'), findsOneWidget);
    expect(nativeHandoffs, 1);
  });

  testWidgets('startup work can outlast the reel without exposing the router', (
    tester,
  ) async {
    final initialization = Completer<void>();
    var nativeHandoffs = 0;

    await tester.pumpWidget(
      CatchConsumerBootstrap(
        initialize: () => initialization.future,
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () => nativeHandoffs += 1,
        playIntro: false,
        prepareFirstFrame: _prepareFirstFrame,
      ),
    );
    await _pumpConsumerBootstrap(tester);

    expect(find.text('Initialized app'), findsNothing);
    expect(_landedLine(), findsOneWidget);
    expect(nativeHandoffs, 1);

    initialization.complete();
    await _pumpConsumerBootstrap(tester);

    expect(find.text('Initialized app'), findsOneWidget);
  });

  testWidgets('handoff never overlaps independent MaterialApp roots', (
    tester,
  ) async {
    final initialization = Completer<void>();

    await tester.pumpWidget(
      CatchConsumerBootstrap(
        initialize: () => initialization.future,
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () {},
        playIntro: false,
        prepareFirstFrame: _prepareFirstFrame,
      ),
    );
    await _pumpConsumerBootstrap(tester);

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byKey(CatchConsumerBootstrap.bootKey), findsOneWidget);

    initialization.complete();
    await tester.pump();
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byKey(CatchConsumerBootstrap.bootKey), findsNothing);
    expect(find.byKey(CatchConsumerBootstrap.initializedKey), findsOneWidget);
    expect(find.text('Initialized app'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'bootstrap failure is retryable and never repeats native handoff',
    (tester) async {
      var attempts = 0;
      var nativeHandoffs = 0;
      final reportedErrors = <(Object, StackTrace)>[];

      await tester.pumpWidget(
        CatchConsumerBootstrap(
          initialize: () async {
            attempts += 1;
            if (attempts == 1) throw StateError('startup failed');
          },
          onInitializationError: (error, stackTrace) {
            reportedErrors.add((error, stackTrace));
          },
          initializedAppBuilder: (_) =>
              const MaterialApp(home: Text('Initialized app')),
          onNativeSplashReady: () => nativeHandoffs += 1,
          playIntro: false,
          prepareFirstFrame: _prepareFirstFrame,
        ),
      );
      await _pumpConsumerBootstrap(tester);

      expect(find.byKey(CatchConsumerBootstrap.failureKey), findsOneWidget);
      expect(find.widgetWithText(CatchButton, 'Try again'), findsOneWidget);
      expect(reportedErrors, hasLength(1));
      expect(reportedErrors.single.$1, isA<StateError>());
      expect(reportedErrors.single.$2.toString(), isNotEmpty);

      await tester.tap(find.widgetWithText(CatchButton, 'Try again'));
      await _pumpConsumerBootstrap(tester);

      expect(attempts, 2);
      expect(reportedErrors, hasLength(1));
      expect(nativeHandoffs, 1);
      expect(find.text('Initialized app'), findsOneWidget);
    },
  );

  testWidgets('boot reel lands without mounting logged-out actions', (
    tester,
  ) async {
    var firstFrames = 0;
    var completions = 0;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: CatchConsumerBootScreen(
          playIntro: false,
          onFirstFlutterFrameReady: () => firstFrames += 1,
          onAnimationComplete: () => completions += 1,
          prepareFirstFrame: _prepareFirstFrame,
        ),
      ),
    );
    await _pumpConsumerBootstrap(tester);

    expect(firstFrames, 1);
    expect(completions, 1);
    expect(_landedLine(), findsOneWidget);
    expect(
      find.widgetWithText(CatchButton, 'Continue with phone'),
      findsNothing,
    );
    expect(find.widgetWithText(CatchButton, 'See what\'s on'), findsNothing);
  });

  testWidgets('first frame redraws the native launch mark at the native rect', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var firstFrames = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: CatchConsumerBootScreen(
          onFirstFlutterFrameReady: () => firstFrames += 1,
          onAnimationComplete: () {},
          prepareFirstFrame: _prepareFirstFrame,
        ),
      ),
    );

    // The native splash centres a launchMarkExtent square on the ground
    // colour; the first Flutter frame must draw the same picture.
    final mark = find.byKey(WelcomeReelViewport.markKey);
    expect(mark, findsOneWidget);
    expect(
      tester.getRect(find.descendant(of: mark, matching: find.byType(Image))),
      Rect.fromCenter(
        center: const Offset(393 / 2, 852 / 2),
        width: CatchWelcomeTokens.launchMarkExtent,
        height: CatchWelcomeTokens.launchMarkExtent,
      ),
    );
    final image = tester.widget<Image>(
      find.descendant(of: mark, matching: find.byType(Image)),
    );
    expect(
      (image.image as AssetImage).assetName,
      WelcomeLaunchImage.lightAsset,
    );
    final canvas = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byKey(CatchConsumerBootScreen.reelKey),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(canvas.color, CatchTokens.light.surface);

    // The reel then rolls the mark away and lands on the centred line.
    await tester.pump();
    expect(firstFrames, 1);
    await tester.pump();
    await tester.pump(WelcomeReelTimeline.duration);
    await tester.pump();
    expect(_landedLine(), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(WelcomeSceneLayout.lineKey)).dy,
      closeTo(852 / 2, 0.1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion cross-fades the mark into the landed line', (
    tester,
  ) async {
    var completions = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(393, 852),
            disableAnimations: true,
          ),
          child: CatchConsumerBootScreen(
            onFirstFlutterFrameReady: () {},
            onAnimationComplete: () => completions += 1,
            prepareFirstFrame: _prepareFirstFrame,
          ),
        ),
      ),
    );
    // Hand over the first frame, then let the controller's ticker start.
    await tester.pump();
    await tester.pump();
    await tester.pump(CatchMotion.welcomeReducedCrossfade ~/ 2);

    // Mid fade both the mark and the landed line are on screen, in place.
    expect(find.byKey(WelcomeReelViewport.markKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(WelcomeSceneLayout.lineKey),
        matching: find.text('out more.'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(WelcomeSceneLayout.lineKey),
        matching: find.text('running.'),
      ),
      findsNothing,
    );

    await tester.pump(CatchMotion.welcomeReducedCrossfade);
    await tester.pump();
    expect(completions, 1);
    expect(_landedLine(), findsOneWidget);
  });
}

Finder _landedLine() => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == 'Get out more.' &&
      widget.key == WelcomeSceneLayout.lineKey,
);

Future<void> _prepareFirstFrame(BuildContext context, String asset) async {}

Future<void> _pumpConsumerBootstrap(WidgetTester tester) async {
  await pumpFeatureUi(tester);
}
