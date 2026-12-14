import 'dart:math' as math;

import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/routing/route_contract.dart' as app_router;
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

part 'welcome_motion.dart';

class OnboardingWelcomeBody extends ConsumerStatefulWidget {
  const OnboardingWelcomeBody({super.key, this.playIntro = true});

  static const splashTapTargetKey = ValueKey<String>(
    'welcome-splash-tap-target',
  );

  /// Allows tests and deterministic capture tools to render the landed state.
  final bool playIntro;

  @override
  ConsumerState<OnboardingWelcomeBody> createState() =>
      _OnboardingWelcomeBodyState();
}

class _OnboardingWelcomeBodyState extends ConsumerState<OnboardingWelcomeBody>
    with TickerProviderStateMixin {
  late final AnimationController _reelController;
  late final AnimationController _landingController;
  late final Listenable _sceneListenable;

  bool _started = false;
  bool _landed = false;
  bool _shownLogged = false;

  @override
  void initState() {
    super.initState();
    _reelController = AnimationController(
      vsync: this,
      duration: WelcomeReelTimeline.duration,
    )..addStatusListener(_handleReelStatus);
    _landingController = AnimationController(
      vsync: this,
      duration: CatchMotion.welcomeLandingReveal,
    );
    _sceneListenable = Listenable.merge([_reelController, _landingController]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.of(context).disableAnimations;
    final bootPlayedReel = StartupAnimationScope.maybeOf(context) ?? false;
    final renderLanded = !widget.playIntro || reducedMotion || bootPlayedReel;
    _logShown(
      renderLanded
          ? reducedMotion
                ? context.l10n.onboardingWelcomePageVisiblecopyReducedMotion
                : context.l10n.onboardingWelcomePageVisiblecopyDirect
          : context.l10n.onboardingWelcomePageVisiblecopyAnimated,
    );
    if (renderLanded) {
      // After the cold-start reel the line is already in place: only the copy
      // and actions under it arrive, so the route swap is invisible.
      _land(
        revealImmediately: !widget.playIntro || reducedMotion,
        notify: _started,
      );
      return;
    }
    if (!_started && !_landed) {
      _started = true;
      _reelController.forward();
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingWelcomeBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playIntro && !widget.playIntro) {
      _land(revealImmediately: true);
    }
  }

  @override
  void dispose() {
    _reelController
      ..removeStatusListener(_handleReelStatus)
      ..dispose();
    _landingController.dispose();
    super.dispose();
  }

  void _handleReelStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_landed) {
      HapticFeedback.selectionClick();
      _land(revealImmediately: false);
    }
  }

  void _skip() {
    if (!_landed) {
      _logSkipped();
      _land(revealImmediately: false);
    }
  }

  void _land({required bool revealImmediately, bool notify = true}) {
    final wasLanded = _landed;
    _started = true;
    _landed = true;
    _reelController
      ..stop()
      ..value = 1;
    if (revealImmediately) {
      _landingController.value = 1;
    } else if (_landingController.value == 0) {
      _landingController.forward();
    }
    if (notify && mounted && !wasLanded) {
      setState(() {});
    }
  }

  void _logShown(String motion) {
    if (_shownLogged) return;
    _shownLogged = true;
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.welcomeSplashShown,
          parameters: {AnalyticsParameters.splashMotion: motion},
        );
  }

  void _logSkipped() {
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.welcomeSplashSkipped,
          parameters: {
            AnalyticsParameters.splashMotion:
                context.l10n.onboardingWelcomePageVisiblecopyAnimated,
          },
        );
  }

  void _logCta(String cta) {
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.welcomeCtaTapped,
          parameters: {AnalyticsParameters.cta: cta},
        );
  }

  @override
  Widget build(BuildContext context) {
    return WelcomeSurface(
      tapTargetKey: OnboardingWelcomeBody.splashTapTargetKey,
      onSkip: _landed ? null : _skip,
      child: AnimatedBuilder(
        animation: _sceneListenable,
        builder: (context, _) => WelcomeSceneLayout(
          frame: _landed
              ? WelcomeReelFrame.landed
              : WelcomeReelTimeline.frameAtProgress(_reelController.value),
          landingValue: _landingController.value,
          onContinue: () {
            _logCta(context.l10n.onboardingWelcomePageVisiblecopyContinuePhone);
            context.go(_authLocation(context));
          },
          onExplore: () {
            _logCta(context.l10n.onboardingWelcomePageVisiblecopySeeWhatsOn);
            context.goNamed(app_router.Routes.exploreScreen.name);
          },
        ),
      ),
    );
  }
}

/// The first-run canvas: the theme's ground (white in light, ink in dark),
/// the native splash's own colour, edge to edge, with a tap that skips the
/// reel while it plays.
class WelcomeSurface extends StatelessWidget {
  const WelcomeSurface({
    super.key,
    required this.child,
    required this.onSkip,
    this.tapTargetKey,
  });

  final Widget child;

  /// Skips the reel; null once it has landed.
  final VoidCallback? onSkip;

  final Key? tapTargetKey;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final overlay = dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: t.surface,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      child: ColoredBox(
        color: t.surface,
        child: Semantics(
          button: onSkip != null,
          label: onSkip == null
              ? null
              : context.l10n.onboardingWelcomePageLabelSkipWelcomeAnimation,
          onTap: onSkip,
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          child: GestureDetector(
            key: tapTargetKey,
            behavior: HitTestBehavior.opaque,
            onTap: onSkip,
            child: SizedBox.expand(child: child),
          ),
        ),
      ),
    );
  }
}

/// The Welcome scene. The reel line sits on the screen's vertical centre,
/// where the native splash centred the launch mark; `Get` sits one row above
/// it. Nothing in the line moves once it lands: the body copy and the actions
/// arrive under it.
class WelcomeSceneLayout extends StatelessWidget {
  const WelcomeSceneLayout({
    super.key,
    required this.frame,
    required this.landingValue,
    required this.onContinue,
    required this.onExplore,
    this.showLandingContent = true,
  });

  static const leadKey = ValueKey<String>('welcome-reel-lead');
  static const lineKey = ValueKey<String>('welcome-reel-line');
  static const bodyKey = ValueKey<String>('welcome-reel-body');

  final WelcomeReelFrame frame;
  final double landingValue;
  final VoidCallback onContinue;
  final VoidCallback onExplore;
  final bool showLandingContent;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final buttonsBottom = math.max(
      CatchWelcomeTokens.welcomeButtonsBottom,
      CatchTabViewportScope.scrollTerminalClearanceOf(
        context,
        extra: CatchSpacing.s4,
      ),
    );
    final landed = showLandingContent && frame.isLanded;

    // Two equal halves around the line keep it on the screen's centre, where
    // the native splash centred the launch mark.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
            child: Opacity(
              key: leadKey,
              opacity: frame.leadOpacity,
              child: CatchWelcomeText(
                text: context.l10n.onboardingWelcomePageTextCatch,
                color: t.ink,
              ),
            ),
          ),
        ),
        Semantics(
          key: lineKey,
          label: frame.isLanded
              ? '${context.l10n.onboardingWelcomePageTextCatch} '
                    '$welcomeLandingPhrase.'
              : null,
          excludeSemantics: true,
          child: SizedBox(
            height: CatchWelcomeTokens.welcomeReelRowHeight,
            child: WelcomeReelViewport(frame: frame),
          ),
        ),
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (landed) ...[
                Positioned(
                  key: bodyKey,
                  left: CatchWelcomeTokens.welcomeBodyHorizontalPadding,
                  right: CatchWelcomeTokens.welcomeBodyHorizontalPadding,
                  top: CatchWelcomeTokens.welcomeLineToBodyGap,
                  child: WelcomeRevealTransition(
                    landingValue: landingValue,
                    order: 0,
                    child: CatchText(
                      context.l10n.onboardingWelcomePageTextShowUpToSomething,
                      tone: CatchTextTone.secondary,
                      align: TextAlign.center,
                    ),
                  ),
                ),
                Positioned(
                  left: CatchWelcomeTokens.welcomeButtonsHorizontalPadding,
                  right: CatchWelcomeTokens.welcomeButtonsHorizontalPadding,
                  bottom: buttonsBottom,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: CatchWelcomeTokens.welcomeMaxWidth,
                      ),
                      child: IgnorePointer(
                        ignoring: _revealProgress(landingValue, 1) < 1,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            WelcomeRevealTransition(
                              landingValue: landingValue,
                              order: 1,
                              child: CatchButton(
                                label: context
                                    .l10n
                                    .onboardingWelcomePageLabelContinueWithPhone,
                                onPressed: onContinue,
                                fullWidth: true,
                              ),
                            ),
                            const SizedBox(
                              height: CatchWelcomeTokens.welcomeButtonGap,
                            ),
                            WelcomeRevealTransition(
                              landingValue: landingValue,
                              order: 2,
                              child: CatchButton(
                                label: context
                                    .l10n
                                    .onboardingWelcomePageLabelSeeWhatSOn,
                                onPressed: onExplore,
                                variant: CatchButtonVariant.secondary,
                                fullWidth: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The one-line window the reel rolls through. Row 0 is the launch mark
/// image itself, so the native splash, the first Flutter frame and the reel's
/// first row are one picture.
class WelcomeReelViewport extends StatelessWidget {
  const WelcomeReelViewport({super.key, required this.frame});

  static const markKey = ValueKey<String>('welcome-reel-launch-mark');

  final WelcomeReelFrame frame;

  @override
  Widget build(BuildContext context) {
    const rowHeight = CatchWelcomeTokens.welcomeReelRowHeight;
    final fade = frame.markFade;
    final rows = <Widget>[];
    if (fade != null) {
      rows
        ..add(
          WelcomeReelRow(
            index: 0,
            offset: 0,
            opacity: 1 - fade,
            cursorVisible: frame.cursorVisible,
          ),
        )
        ..add(
          WelcomeReelRow(
            index: welcomeLandingRow,
            offset: 0,
            opacity: fade,
            cursorVisible: frame.cursorVisible,
          ),
        );
    } else {
      for (var index = 0; index <= welcomeLandingRow; index += 1) {
        final offset = (index - frame.position) * rowHeight;
        if (offset.abs() >= rowHeight) continue;
        rows.add(
          WelcomeReelRow(
            index: index,
            offset: offset,
            opacity: CatchOpacity.visible,
            cursorVisible: frame.cursorVisible,
          ),
        );
      }
    }

    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
    return ClipRect(
      child: Stack(clipBehavior: Clip.none, children: rows),
    );
  }
}

/// One row of [WelcomeReelViewport]: the launch mark (row 0), a verb in its
/// activity pigment, or the landed `out more.` in ink with the brand's stop.
class WelcomeReelRow extends StatelessWidget {
  const WelcomeReelRow({
    super.key,
    required this.index,
    required this.offset,
    required this.opacity,
    required this.cursorVisible,
  });

  final int index;
  final double offset;
  final double opacity;
  final bool cursorVisible;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final Widget child;
    if (index == 0) {
      child = WelcomeLaunchImage(
        key: WelcomeReelViewport.markKey,
        cursorVisible: cursorVisible,
      );
    } else if (index == welcomeLandingRow) {
      child = CatchWelcomeText(
        text: welcomeLandingPhrase,
        color: t.ink,
        periodColor: CatchWelcomeColors.wordmarkBlank,
      );
    } else {
      final phrase = welcomePhraseBank[index - 1];
      final pigment = ActivityPalette.of(
        context,
      ).forKind(phrase.activityKind).accent;
      child = CatchWelcomeText(
        text: phrase.object,
        color: pigment,
        periodColor: pigment,
      );
    }

    return Positioned(
      left: 0,
      right: 0,
      top: offset,
      height: CatchWelcomeTokens.welcomeReelRowHeight,
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      child: Opacity(opacity: opacity, child: child),
    );
  }
}

/// The native launch mark, drawn at the native rect: a
/// [CatchWelcomeTokens.launchMarkExtent] square centred on its row, which
/// itself sits on the screen's centre.
class WelcomeLaunchImage extends StatelessWidget {
  const WelcomeLaunchImage({super.key, this.cursorVisible = true});

  static const lightAsset = 'assets/branding/catch_launch_mark_light.png';
  static const darkAsset = 'assets/branding/catch_launch_mark_dark.png';
  static const lightCursorOffAsset =
      'assets/branding/catch_launch_mark_cursor_off_light.png';
  static const darkCursorOffAsset =
      'assets/branding/catch_launch_mark_cursor_off_dark.png';

  final bool cursorVisible;

  static String assetFor(Brightness brightness, {bool cursorVisible = true}) {
    final dark = brightness == Brightness.dark;
    if (cursorVisible) return dark ? darkAsset : lightAsset;
    return dark ? darkCursorOffAsset : lightCursorOffAsset;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return OverflowBox(
      minWidth: CatchWelcomeTokens.launchMarkExtent,
      maxWidth: CatchWelcomeTokens.launchMarkExtent,
      minHeight: CatchWelcomeTokens.launchMarkExtent,
      maxHeight: CatchWelcomeTokens.launchMarkExtent,
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      child: Image.asset(
        assetFor(brightness, cursorVisible: cursorVisible),
        width: CatchWelcomeTokens.launchMarkExtent,
        height: CatchWelcomeTokens.launchMarkExtent,
        gaplessPlayback: true,
        semanticLabel: Brand.name,
      ),
    );
  }
}

class WelcomeRevealTransition extends StatelessWidget {
  const WelcomeRevealTransition({
    super.key,
    required this.landingValue,
    required this.order,
    required this.child,
  });

  final double landingValue;
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final progress = _revealProgress(landingValue, order);

    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(
          0,
          (1 - progress) * CatchWelcomeTokens.welcomeRevealOffsetY,
        ),
        child: child,
      ),
    );
  }
}
