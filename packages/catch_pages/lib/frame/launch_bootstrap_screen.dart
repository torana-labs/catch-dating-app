import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/frame/launch_boot_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

typedef BootstrapInitializer = Future<void> Function();
typedef BootstrapErrorReporter =
    void Function(Object error, StackTrace stackTrace);
typedef InitializedAppBuilder = Widget Function(BuildContext context);

/// The mobile apps' process bootstrap, Consumer and Host.
///
/// The boot screen and critical initialization start concurrently. The real
/// app mounts only after both complete, so router/auth changes cannot dispose
/// the launch reel midway through a cold launch.
///
/// Neither can hold the launch forever. Initialization that outlasts
/// [initializationTimeout] fails into the error screen with its retry, and a
/// boot screen that has not reported its end by [animationCap] is treated as
/// done.
class LaunchBootstrapScreen extends StatefulWidget {
  const LaunchBootstrapScreen({
    super.key,
    required this.initialize,
    required this.initializedAppBuilder,
    required this.onNativeSplashReady,
    this.onInitializationError,
    required this.handoff,
    this.playIntro = true,
    this.reelMemory = const SharedPreferencesStartupReelMemory(),
    this.initializationTimeout = CatchMotion.launchStartupCap,
    this.animationCap = CatchMotion.launchStartupCap,
  });

  static const bootKey = ValueKey<String>('launch-bootstrap-boot');
  static const failureKey = ValueKey<String>('launch-bootstrap-failure');
  static const initializedKey = ValueKey<String>(
    'launch-bootstrap-initialized',
  );

  final BootstrapInitializer initialize;
  final InitializedAppBuilder initializedAppBuilder;
  final VoidCallback onNativeSplashReady;
  final BootstrapErrorReporter? onInitializationError;
  final bool playIntro;

  /// Where the boot screen leaves the wordmark for the app's first frame.
  final StartupBrandHandoff handoff;

  /// Whether this device has played the reel already.
  final StartupReelMemory reelMemory;

  /// How long initialization may run before the launch shows its error.
  final Duration initializationTimeout;

  /// How long the boot screen may run before the launch goes on without it.
  final Duration animationCap;

  @override
  State<LaunchBootstrapScreen> createState() => _LaunchBootstrapScreenState();
}

class _LaunchBootstrapScreenState extends State<LaunchBootstrapScreen> {
  var _attempt = 0;
  var _animationComplete = false;
  var _initializationComplete = false;
  var _nativeSplashRemoved = false;
  Object? _initializationError;
  Timer? _animationCap;

  @override
  void initState() {
    super.initState();
    _animationCap = Timer(widget.animationCap, _handleAnimationComplete);
    unawaited(_initialize());
  }

  @override
  void dispose() {
    _animationCap?.cancel();
    super.dispose();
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
      await widget.initialize().timeout(widget.initializationTimeout);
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
    _animationCap?.cancel();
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
        key: LaunchBootstrapScreen.initializedKey,
        child: widget.initializedAppBuilder(context),
      );
    } else {
      final Key subtreeKey;
      final Widget home;
      if (_animationComplete && _initializationError != null) {
        subtreeKey = LaunchBootstrapScreen.failureKey;
        home = Builder(
          builder: (context) => CatchLocalizedErrorScaffold(
            _initializationError!,
            title: context.l10n.launchFailed,
            onRetry: _retry,
          ),
        );
      } else {
        subtreeKey = LaunchBootstrapScreen.bootKey;
        home = LaunchBootScreen(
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
