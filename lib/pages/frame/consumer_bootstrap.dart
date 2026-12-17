import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef CatchBootstrapInitializer = Future<void> Function();
typedef CatchBootstrapErrorReporter =
    void Function(Object error, StackTrace stackTrace);
typedef CatchInitializedAppBuilder = Widget Function(BuildContext context);

/// Consumer-only process bootstrap.
///
/// The boot screen and critical initialization start concurrently. The real
/// app mounts only after both complete, so router/auth changes cannot dispose
/// the launch reel midway through a cold launch.
class CatchConsumerBootstrap extends StatefulWidget {
  const CatchConsumerBootstrap({
    super.key,
    required this.initialize,
    required this.initializedAppBuilder,
    required this.onNativeSplashReady,
    this.onInitializationError,
    required this.handoff,
    this.playIntro = true,
    this.reelMemory = const SharedPreferencesStartupReelMemory(),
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

  /// Where the boot screen leaves the wordmark for the app's first frame.
  final StartupBrandHandoff handoff;

  /// Whether this device has played the reel already.
  final StartupReelMemory reelMemory;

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
          handoff: widget.handoff,
          reelMemory: widget.reelMemory,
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

/// The Consumer cold-start surface shown above auth and routing.
///
/// Its first Flutter frame draws the launch screen's stack, out over more,
/// where the native launch screen centres it on night ink, so removing the
/// native splash changes no pixel. On a device's first launch the stack then
/// runs the reel ([CatchBrandReelTimeline]) and the second line rises to
/// join the first, the wordmark whole; on every later launch, and with
/// reduced motion, it stays as it is. Either way it records how it leaves
/// the wordmark in the [StartupBrandHandoff], whose overlay carries it on
/// into the first screen.
class CatchConsumerBootScreen extends StatefulWidget {
  const CatchConsumerBootScreen({
    super.key,
    required this.onFirstFlutterFrameReady,
    required this.onAnimationComplete,
    required this.handoff,
    this.playIntro = true,
    this.reelMemory = const SharedPreferencesStartupReelMemory(),
  });

  static const reelKey = ValueKey<String>('consumer-boot-reel');
  static const tapTargetKey = ValueKey<String>('consumer-boot-tap-target');

  final VoidCallback onFirstFlutterFrameReady;
  final VoidCallback onAnimationComplete;
  final StartupBrandHandoff handoff;
  final bool playIntro;
  final StartupReelMemory reelMemory;

  @override
  State<CatchConsumerBootScreen> createState() =>
      _CatchConsumerBootScreenState();
}

enum _BootPhase { splash, preRoll, reel, joining, landed }

class _CatchConsumerBootScreenState extends State<CatchConsumerBootScreen>
    with TickerProviderStateMixin {
  late final AnimationController _preRoll = AnimationController(
    vsync: this,
    duration: CatchMotion.launchReelPreRoll,
  );
  late final AnimationController _reel = AnimationController(
    vsync: this,
    duration: CatchMotion.launchReelSpan(CatchBrandReelTimeline.durationMs),
  );
  late final AnimationController _join = AnimationController(
    vsync: this,
    duration: CatchMotion.launchReelJoin,
  );
  late final Listenable _scene = Listenable.merge([_preRoll, _reel, _join]);

  var _phase = _BootPhase.splash;
  var _firstFrameScheduled = false;
  var _joined = false;
  var _completionSent = false;
  Timer? _settle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_firstFrameScheduled) return;
    _firstFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFirstFlutterFrameReady();
      unawaited(_start());
    });
  }

  @override
  void didUpdateWidget(covariant CatchConsumerBootScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playIntro && !widget.playIntro) _skip();
  }

  Future<void> _start() async {
    if (!widget.playIntro || MediaQuery.disableAnimationsOf(context)) {
      _land();
      return;
    }
    final played = await widget.reelMemory.hasPlayed();
    if (!mounted || _phase != _BootPhase.splash) return;
    if (played) {
      _land();
      return;
    }
    unawaited(widget.reelMemory.markPlayed());
    setState(() => _phase = _BootPhase.preRoll);
    if (!await _completes(_preRoll) || _phase != _BootPhase.preRoll) return;
    setState(() => _phase = _BootPhase.reel);
    if (!await _completes(_reel) || _phase != _BootPhase.reel) return;
    _rise();
  }

  /// Runs [controller] to its end; false if it was stopped or this screen
  /// went away first.
  Future<bool> _completes(AnimationController controller) async {
    try {
      await controller.forward().orCancel;
    } on TickerCanceled {
      return false;
    }
    return mounted;
  }

  void _rise() {
    setState(() => _phase = _BootPhase.joining);
    _joined = true;
    unawaited(
      _completes(_join).then((completed) {
        if (completed) _settle = Timer(CatchMotion.launchReelSettle, _land);
      }),
    );
  }

  void _skip() {
    switch (_phase) {
      case _BootPhase.preRoll:
      case _BootPhase.reel:
        _preRoll.stop();
        _reel
          ..stop()
          ..value = 1;
        _rise();
      case _BootPhase.splash:
      case _BootPhase.joining:
      case _BootPhase.landed:
        break;
    }
  }

  void _land() {
    if (!mounted || _completionSent) return;
    setState(() => _phase = _BootPhase.landed);
    _completionSent = true;
    widget.handoff.begin(
      _joined ? CatchBrandReelMode.joined : CatchBrandReelMode.stacked,
    );
    widget.onAnimationComplete();
  }

  double _scaleBlend() => switch (_phase) {
    _BootPhase.splash => 0,
    _BootPhase.preRoll => CatchMotion.easeInOutCurve.transform(_preRoll.value),
    _BootPhase.landed when !_joined => 0,
    _ => 1,
  };

  CatchBrandReelFrame _frame() => switch (_phase) {
    _BootPhase.splash || _BootPhase.preRoll => CatchBrandReelFrame.splash,
    _BootPhase.reel => CatchBrandReelTimeline.frameAt(
      _reel.value * CatchBrandReelTimeline.durationMs,
    ),
    _BootPhase.joining => CatchBrandReelFrame.settled.withJoin(
      CatchMotion.launchReelJoinCurve.transform(_join.value),
    ),
    _BootPhase.landed =>
      _joined
          ? CatchBrandReelFrame.settled.withJoin(1)
          : CatchBrandReelFrame.splash,
  };

  @override
  void dispose() {
    _settle?.cancel();
    _preRoll.dispose();
    _reel.dispose();
    _join.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skippable = _phase == _BootPhase.preRoll || _phase == _BootPhase.reel;
    return Semantics(
      key: CatchConsumerBootScreen.reelKey,
      container: true,
      label: context.l10n.appTitleConsumer,
      child: AnimatedBuilder(
        animation: _scene,
        builder: (context, _) => CatchBrandReel(
          key: CatchConsumerBootScreen.tapTargetKey,
          frame: _frame(),
          scaleBlend: _scaleBlend(),
          onTap: skippable ? _skip : null,
        ),
      ),
    );
  }
}
