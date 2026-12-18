import 'dart:async';

import 'package:catch_dating_app/pages/frame/app_bootstrap.dart';
import 'package:catch_dating_app/pages/frame/launch_boot_screen.dart';
import 'package:catch_dating_app/pages/frame/launch_bootstrap_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('animated bootstrap runs on mobile for both apps', () {
    expect(
      usesAnimatedBootstrap(
        appRole: AppRole.consumer,
        isWeb: false,
        platform: TargetPlatform.iOS,
      ),
      isTrue,
    );
    expect(
      usesAnimatedBootstrap(
        appRole: AppRole.consumer,
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      isTrue,
    );
    expect(
      usesAnimatedBootstrap(
        appRole: AppRole.host,
        isWeb: false,
        platform: TargetPlatform.iOS,
      ),
      isTrue,
    );
    expect(
      usesAnimatedBootstrap(
        appRole: AppRole.host,
        isWeb: true,
        platform: TargetPlatform.iOS,
      ),
      isFalse,
    );
    expect(
      usesAnimatedBootstrap(
        appRole: AppRole.consumer,
        isWeb: true,
        platform: TargetPlatform.iOS,
      ),
      isFalse,
    );
    expect(
      usesAnimatedBootstrap(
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
      LaunchBootstrapScreen(
        initialize: () async {},
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () => nativeHandoffs += 1,
        handoff: StartupBrandHandoff(),
        reelMemory: InMemoryStartupReelMemory(),
      ),
    );

    expect(find.text('Initialized app'), findsNothing);
    expect(find.byKey(LaunchBootstrapScreen.bootKey), findsOneWidget);

    // The reel is playing; the app waits until a tap skips it to the join.
    await tester.pump();
    await tester.pump();
    await pumpFeatureUiFor(tester, CatchMotion.launchReelPreRoll);
    expect(find.text('Initialized app'), findsNothing);
    await tester.tap(find.byKey(LaunchBootScreen.tapTargetKey));
    await tester.pump();
    await pumpFeatureUiFor(tester, CatchMotion.launchReelJoin);
    await pumpFeatureUiFor(tester, CatchMotion.launchReelSettle);
    await pumpFeatureUiFor(tester, CatchMotion.launchReelSettle);
    await _pumpBootstrap(tester);

    expect(find.text('Initialized app'), findsOneWidget);
    expect(nativeHandoffs, 1);
  });

  testWidgets('startup work can outlast the reel without exposing the router', (
    tester,
  ) async {
    final initialization = Completer<void>();
    var nativeHandoffs = 0;

    await tester.pumpWidget(
      LaunchBootstrapScreen(
        initialize: () => initialization.future,
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () => nativeHandoffs += 1,
        playIntro: false,
        handoff: StartupBrandHandoff(),
        reelMemory: InMemoryStartupReelMemory(played: true),
      ),
    );
    await _pumpBootstrap(tester);

    expect(find.text('Initialized app'), findsNothing);
    expect(find.byType(CatchBrandReel), findsOneWidget);
    expect(nativeHandoffs, 1);

    initialization.complete();
    await _pumpBootstrap(tester);

    expect(find.text('Initialized app'), findsOneWidget);
  });

  testWidgets('handoff never overlaps independent MaterialApp roots', (
    tester,
  ) async {
    final initialization = Completer<void>();

    await tester.pumpWidget(
      LaunchBootstrapScreen(
        initialize: () => initialization.future,
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () {},
        playIntro: false,
        handoff: StartupBrandHandoff(),
        reelMemory: InMemoryStartupReelMemory(played: true),
      ),
    );
    await _pumpBootstrap(tester);

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byKey(LaunchBootstrapScreen.bootKey), findsOneWidget);

    initialization.complete();
    await tester.pump();
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byKey(LaunchBootstrapScreen.bootKey), findsNothing);
    expect(find.byKey(LaunchBootstrapScreen.initializedKey), findsOneWidget);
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
        LaunchBootstrapScreen(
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
          handoff: StartupBrandHandoff(),
          reelMemory: InMemoryStartupReelMemory(played: true),
        ),
      );
      await _pumpBootstrap(tester);

      expect(find.byKey(LaunchBootstrapScreen.failureKey), findsOneWidget);
      expect(find.widgetWithText(CatchButton, 'Try again'), findsOneWidget);
      expect(reportedErrors, hasLength(1));
      expect(reportedErrors.single.$1, isA<StateError>());
      expect(reportedErrors.single.$2.toString(), isNotEmpty);

      await tester.tap(find.widgetWithText(CatchButton, 'Try again'));
      await _pumpBootstrap(tester);

      expect(attempts, 2);
      expect(reportedErrors, hasLength(1));
      expect(nativeHandoffs, 1);
      expect(find.text('Initialized app'), findsOneWidget);
    },
  );

  // The TestFlight stall of 18 Dec 2026: in a release build the reel
  // memory's read threw while Firebase was still starting, and the boot
  // screen never landed, so the app never mounted.
  testWidgets('a reel memory that throws still lands on the stack', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff();
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: _ThrowingReelMemory(),
        onComplete: () => completions += 1,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(completions, 1);
    expect(handoff.pose, CatchBrandReelMode.stacked);
    // The failure is reported, not swallowed.
    expect(tester.takeException(), isA<StateError>());
  });

  testWidgets('a reel memory that never answers lands at the cap', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff();
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: _SilentReelMemory(),
        onComplete: () => completions += 1,
      ),
    );
    await tester.pump();
    expect(completions, 0);

    await pumpFeatureUiFor(tester, LaunchBootScreen.landingCap);
    expect(completions, 1);
    expect(handoff.pose, CatchBrandReelMode.stacked);
  });

  testWidgets('initialization that never finishes shows the error and retry', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      LaunchBootstrapScreen(
        initialize: () {
          attempts += 1;
          return attempts == 1 ? Completer<void>().future : Future.value();
        },
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () {},
        playIntro: false,
        handoff: StartupBrandHandoff(),
        reelMemory: InMemoryStartupReelMemory(played: true),
        initializationTimeout: const Duration(seconds: 1),
      ),
    );
    await _pumpBootstrap(tester);
    expect(find.text('Initialized app'), findsNothing);

    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(find.byKey(LaunchBootstrapScreen.failureKey), findsOneWidget);

    await tester.tap(find.widgetWithText(CatchButton, 'Try again'));
    await _pumpBootstrap(tester);
    expect(attempts, 2);
    expect(find.text('Initialized app'), findsOneWidget);
  });

  testWidgets('a boot screen that never reports its end is let through', (
    tester,
  ) async {
    await tester.pumpWidget(
      LaunchBootstrapScreen(
        initialize: () async {},
        initializedAppBuilder: (_) =>
            const MaterialApp(home: Text('Initialized app')),
        onNativeSplashReady: () {},
        handoff: StartupBrandHandoff(),
        reelMemory: _SilentReelMemory(),
        animationCap: const Duration(seconds: 2),
      ),
    );
    await _pumpBootstrap(tester);
    expect(find.text('Initialized app'), findsNothing);

    await pumpFeatureUiFor(tester, const Duration(seconds: 2));
    expect(find.text('Initialized app'), findsOneWidget);
  });

  testWidgets('a returning launch lands on the stack the native splash drew', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff();
    var firstFrames = 0;
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: InMemoryStartupReelMemory(played: true),
        onFirstFrame: () => firstFrames += 1,
        onComplete: () => completions += 1,
      ),
    );

    // The first frame is the launch screen's stack at its own scale.
    final first = tester.widget<CatchBrandReel>(find.byType(CatchBrandReel));
    expect(first.frame, same(CatchBrandReelFrame.splash));
    expect(first.scaleBlend, 0);

    await tester.pump();
    await tester.pump();
    expect(firstFrames, 1);
    expect(completions, 1);
    expect(handoff.pose, CatchBrandReelMode.stacked);
  });

  testWidgets('a first launch plays the reel once and joins the wordmark', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff();
    final memory = InMemoryStartupReelMemory();
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: memory,
        onComplete: () => completions += 1,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(memory.played, isTrue);

    await _frames(tester, CatchMotion.launchReelPreRoll);
    await _frames(tester, const Duration(milliseconds: 2500));
    final mid = tester.widget<CatchBrandReel>(find.byType(CatchBrandReel));
    expect(mid.scaleBlend, 1);
    expect(mid.frame!.topOffset, isNot(CatchBrandReelFrame.splash.topOffset));
    expect(completions, 0);

    await _frames(
      tester,
      CatchMotion.launchReelSpan(CatchBrandReelTimeline.durationMs),
    );
    await _frames(tester, CatchMotion.launchReelJoin);
    await _frames(tester, CatchMotion.launchReelSettle * 2);
    expect(completions, 1);
    expect(handoff.pose, CatchBrandReelMode.joined);
    final last = tester.widget<CatchBrandReel>(find.byType(CatchBrandReel));
    expect(last.frame!.joinProgress, 1);
  });

  testWidgets('a tap skips the strips straight to the join', (tester) async {
    final handoff = StartupBrandHandoff();
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: InMemoryStartupReelMemory(),
        onComplete: () => completions += 1,
      ),
    );
    await tester.pump();
    await tester.pump();
    await pumpFeatureUiFor(tester, CatchMotion.launchReelPreRoll);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 800));

    await tester.tap(find.byKey(LaunchBootScreen.tapTargetKey));
    await tester.pump();
    await pumpFeatureUiFor(tester, CatchMotion.launchReelJoin);
    await pumpFeatureUiFor(tester, CatchMotion.launchReelSettle);
    await pumpFeatureUiFor(tester, CatchMotion.launchReelSettle);
    expect(completions, 1);
    expect(handoff.pose, CatchBrandReelMode.joined);
  });

  testWidgets('Host lands on its lockup and never plays the reel', (
    tester,
  ) async {
    final handoff = StartupBrandHandoff(variant: CatchBrandReelVariant.host);
    final memory = InMemoryStartupReelMemory();
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: memory,
        onComplete: () => completions += 1,
      ),
    );

    final first = tester.widget<CatchBrandReel>(find.byType(CatchBrandReel));
    expect(first.variant, CatchBrandReelVariant.host);
    expect(first.frame, same(CatchBrandReelFrame.splash));

    await tester.pump();
    await tester.pump();
    expect(completions, 1);
    expect(memory.played, isFalse);
    expect(handoff.pose, CatchBrandReelMode.stacked);
  });

  testWidgets('reduced motion never plays the reel', (tester) async {
    final handoff = StartupBrandHandoff();
    final memory = InMemoryStartupReelMemory();
    var completions = 0;
    await tester.pumpWidget(
      _bootScreen(
        handoff: handoff,
        memory: memory,
        onComplete: () => completions += 1,
        reducedMotion: true,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(completions, 1);
    expect(memory.played, isFalse);
    expect(handoff.pose, CatchBrandReelMode.stacked);
  });
}

Widget _bootScreen({
  required StartupBrandHandoff handoff,
  required StartupReelMemory memory,
  VoidCallback? onFirstFrame,
  VoidCallback? onComplete,
  bool reducedMotion = false,
}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(393, 852),
        disableAnimations: reducedMotion,
      ),
      child: LaunchBootScreen(
        handoff: handoff,
        reelMemory: memory,
        onFirstFlutterFrameReady: onFirstFrame ?? () {},
        onAnimationComplete: onComplete ?? () {},
      ),
    ),
  );
}

/// Pumps real frames, so each controller's first tick starts its clock.
Future<void> _frames(WidgetTester tester, Duration span) async {
  const frame = Duration(milliseconds: 16);
  for (var t = Duration.zero; t < span; t += frame) {
    await pumpFeatureUiFor(tester, frame);
  }
}

Future<void> _pumpBootstrap(WidgetTester tester) async {
  await pumpFeatureUi(tester);
}

final class _ThrowingReelMemory implements StartupReelMemory {
  @override
  Future<bool> hasPlayed() async =>
      throw StateError('No Firebase App [DEFAULT] has been created');

  @override
  Future<void> markPlayed() async {}
}

final class _SilentReelMemory implements StartupReelMemory {
  @override
  Future<bool> hasPlayed() => Completer<bool>().future;

  @override
  Future<void> markPlayed() async {}
}
