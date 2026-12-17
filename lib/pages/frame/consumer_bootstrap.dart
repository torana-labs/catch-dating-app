import 'dart:async';

import 'package:catch_dating_app/pages/start/onboarding_welcome_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

typedef CatchBootstrapInitializer = Future<void> Function();
typedef CatchBootstrapErrorReporter =
    void Function(Object error, StackTrace stackTrace);
typedef CatchInitializedAppBuilder = Widget Function(BuildContext context);
typedef CatchBootFramePreparer =
    Future<void> Function(BuildContext context, String asset);

/// Consumer-only process bootstrap.
///
/// The boot reel and critical initialization start concurrently. The real app
/// mounts only after both complete, so router/auth changes cannot dispose the
/// startup animation midway through a cold launch.
class CatchConsumerBootstrap extends StatefulWidget {
  const CatchConsumerBootstrap({
    super.key,
    required this.initialize,
    required this.initializedAppBuilder,
    required this.onNativeSplashReady,
    this.onInitializationError,
    this.playIntro = true,
    this.prepareFirstFrame,
  });

  static const bootKey = ValueKey<String>('consumer-bootstrap-boot');
  static const failureKey = ValueKey<String>('consumer-bootstrap-failure');
  static const initializedKey = ValueKey<String>(
    'consumer-bootstrap-initialized',
  );

  final CatchBootstrapInitializer initialize;
  final CatchInitializedAppBuilder initializedAppBuilder;
  final VoidCallback onNativeSplashReady;
  final CatchBootstrapErrorReporter? onInitializationError;
  final bool playIntro;
  final CatchBootFramePreparer? prepareFirstFrame;

  @override
  State<CatchConsumerBootstrap> createState() => _CatchConsumerBootstrapState();
}

class _CatchConsumerBootstrapState extends State<CatchConsumerBootstrap> {
  var _attempt = 0;
  var _animationComplete = false;
  var _initializationComplete = false;
  var _nativeSplashRemoved = false;
  Object? _initializationError;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final isRetry = _attempt > 0;
    final attempt = ++_attempt;
    if (isRetry && mounted) {
      setState(() {
        _initializationComplete = false;
        _initializationError = null;
      });
    } else {
      _initializationComplete = false;
      _initializationError = null;
    }

    try {
      await widget.initialize();
      if (!mounted || attempt != _attempt) return;
      setState(() {
        _initializationComplete = true;
      });
    } catch (error, stackTrace) {
      if (!mounted || attempt != _attempt) return;
      widget.onInitializationError?.call(error, stackTrace);
      setState(() {
        _initializationError = error;
      });
    }
  }

  void _handleNativeSplashReady() {
    if (_nativeSplashRemoved) return;
    _nativeSplashRemoved = true;
    widget.onNativeSplashReady();
  }

  void _handleAnimationComplete() {
    if (_animationComplete || !mounted) return;
    setState(() {
      _animationComplete = true;
    });
  }

  void _retry() {
    unawaited(_initialize());
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_animationComplete && _initializationComplete) {
      child = KeyedSubtree(
        key: CatchConsumerBootstrap.initializedKey,
        child: widget.initializedAppBuilder(context),
      );
    } else {
      final Key subtreeKey;
      final Widget home;
      if (_animationComplete && _initializationError != null) {
        subtreeKey = CatchConsumerBootstrap.failureKey;
        home = Builder(
          builder: (context) => CatchLocalizedErrorScaffold(
            _initializationError!,
            onRetry: _retry,
          ),
        );
      } else {
        subtreeKey = CatchConsumerBootstrap.bootKey;
        home = CatchConsumerBootScreen(
          playIntro: widget.playIntro && !_animationComplete,
          onFirstFlutterFrameReady: _handleNativeSplashReady,
          onAnimationComplete: _handleAnimationComplete,
          prepareFirstFrame: widget.prepareFirstFrame,
        );
      }

      child = KeyedSubtree(
        key: subtreeKey,
        child: MaterialApp(
          onGenerateTitle: (context) => AppConfig.appTitleFor(
            consumerTitle: context.l10n.appTitleConsumer,
            hostTitle: context.l10n.appTitleHost,
          ),
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: home,
        ),
      );
    }

    // Do not overlap the bootstrap MaterialApp with the initialized
    // MaterialApp.router. Keeping two independent app roots alive during an
    // AnimatedSwitcher transition can reactivate router GlobalKey elements
    // while their old tree is still deactivating. Replace the root atomically;
    // route-owned transitions begin only after the boot tree is gone.
    return child;
  }
}

/// The animated Consumer cold-start surface shown above auth and routing.
///
/// Its first Flutter frame draws the native launch mark at the native rect
/// (centred, [CatchWelcomeTokens.launchMarkExtent] square) on the native
/// splash colour, so removing the native splash changes no pixel. The mark is
/// then the reel's first row: it rolls away and the reel lands on the same
/// line the Welcome route shows, without mounting the Welcome actions.
class CatchConsumerBootScreen extends StatefulWidget {
  const CatchConsumerBootScreen({
    super.key,
    required this.onFirstFlutterFrameReady,
    required this.onAnimationComplete,
    this.playIntro = true,
    this.prepareFirstFrame,
  });

  static const reelKey = ValueKey<String>('consumer-boot-reel');
  static const tapTargetKey = ValueKey<String>('consumer-boot-tap-target');

  final VoidCallback onFirstFlutterFrameReady;
  final VoidCallback onAnimationComplete;
  final bool playIntro;
  final CatchBootFramePreparer? prepareFirstFrame;

  @override
  State<CatchConsumerBootScreen> createState() =>
      _CatchConsumerBootScreenState();
}

class _CatchConsumerBootScreenState extends State<CatchConsumerBootScreen>
    with TickerProviderStateMixin {
  late final AnimationController _reelController;
  late final AnimationController _crossfadeController;
  late final Listenable _sceneListenable;

  var _assetPreparationStarted = false;
  var _animationStarted = false;
  var _reducedMotion = false;
  var _landed = false;
  var _skipRequested = false;
  var _completionSent = false;

  @override
  void initState() {
    super.initState();
    _reelController = AnimationController(
      vsync: this,
      duration: WelcomeReelTimeline.duration,
    )..addStatusListener(_handleStatus);
    _crossfadeController = AnimationController(
      vsync: this,
      duration: CatchMotion.welcomeReducedCrossfade,
    )..addStatusListener(_handleStatus);
    _sceneListenable = Listenable.merge([
      _reelController,
      _crossfadeController,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_assetPreparationStarted) return;
    _assetPreparationStarted = true;
    unawaited(_prepareMatchingFirstFrame());
  }

  @override
  void didUpdateWidget(covariant CatchConsumerBootScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playIntro && !widget.playIntro) {
      _land();
    }
  }

  Future<void> _prepareMatchingFirstFrame() async {
    final brightness = Theme.of(context).brightness;
    final assets = [
      WelcomeLaunchImage.assetFor(brightness),
      WelcomeLaunchImage.assetFor(brightness, cursorVisible: false),
    ];
    try {
      final prepareFirstFrame = widget.prepareFirstFrame;
      for (final asset in assets) {
        if (prepareFirstFrame == null) {
          await precacheImage(AssetImage(asset), context);
        } else {
          await prepareFirstFrame(context, asset);
        }
        if (!mounted) return;
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Catch consumer bootstrap',
          context: ErrorDescription('while decoding the launch mark'),
        ),
      );
    }
    if (!mounted) return;

    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFirstFlutterFrameReady();
      _startAnimation();
    });
  }

  void _startAnimation() {
    if (_animationStarted) return;
    _animationStarted = true;
    if (!widget.playIntro || _skipRequested) {
      _land();
      return;
    }
    if (MediaQuery.of(context).disableAnimations) {
      setState(() => _reducedMotion = true);
      _crossfadeController.forward();
      return;
    }
    _reelController.forward();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _land();
  }

  void _skip() {
    if (_landed) return;
    // Until the first frame is handed over, landing could unmount this screen
    // before the native splash is removed; land as soon as it is.
    if (!_animationStarted) {
      _skipRequested = true;
      return;
    }
    _land();
  }

  void _land() {
    if (_landed) return;
    _landed = true;
    _reelController.stop();
    _crossfadeController.stop();
    if (mounted) setState(() {});
    _sendCompletion();
  }

  void _sendCompletion() {
    if (_completionSent) return;
    _completionSent = true;
    widget.onAnimationComplete();
  }

  @override
  void dispose() {
    _reelController
      ..removeStatusListener(_handleStatus)
      ..dispose();
    _crossfadeController
      ..removeStatusListener(_handleStatus)
      ..dispose();
    super.dispose();
  }

  WelcomeReelFrame _frame() {
    if (_landed) return WelcomeReelFrame.landed;
    if (_reducedMotion) {
      return WelcomeReelFrame.crossfade(_crossfadeController.value);
    }
    if (!_animationStarted) return WelcomeReelFrame.mark;
    return WelcomeReelTimeline.frameAtProgress(_reelController.value);
  }

  @override
  Widget build(BuildContext context) {
    return WelcomeSurface(
      key: CatchConsumerBootScreen.reelKey,
      tapTargetKey: CatchConsumerBootScreen.tapTargetKey,
      onSkip: _landed ? null : _skip,
      child: AnimatedBuilder(
        animation: _sceneListenable,
        builder: (context, _) => WelcomeSceneLayout(
          frame: _frame(),
          landingValue: 0,
          showLandingContent: false,
          onContinue: _skip,
          onExplore: _skip,
        ),
      ),
    );
  }
}
