import 'dart:async';

import 'package:catch_dating_app/pages/frame/consumer_boot_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

typedef BootstrapInitializer = Future<void> Function();
typedef BootstrapErrorReporter =
    void Function(Object error, StackTrace stackTrace);
typedef InitializedAppBuilder = Widget Function(BuildContext context);

/// Consumer-only process bootstrap.
///
/// The boot screen and critical initialization start concurrently. The real
/// app mounts only after both complete, so router/auth changes cannot dispose
/// the launch reel midway through a cold launch.
class ConsumerBootstrapScreen extends StatefulWidget {
  const ConsumerBootstrapScreen({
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

  final BootstrapInitializer initialize;
  final InitializedAppBuilder initializedAppBuilder;
  final VoidCallback onNativeSplashReady;
  final BootstrapErrorReporter? onInitializationError;
  final bool playIntro;

  /// Where the boot screen leaves the wordmark for the app's first frame.
  final StartupBrandHandoff handoff;

  /// Whether this device has played the reel already.
  final StartupReelMemory reelMemory;

  @override
  State<ConsumerBootstrapScreen> createState() =>
      _ConsumerBootstrapScreenState();
}

class _ConsumerBootstrapScreenState extends State<ConsumerBootstrapScreen> {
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
        key: ConsumerBootstrapScreen.initializedKey,
        child: widget.initializedAppBuilder(context),
      );
    } else {
      final Key subtreeKey;
      final Widget home;
      if (_animationComplete && _initializationError != null) {
        subtreeKey = ConsumerBootstrapScreen.failureKey;
        home = Builder(
          builder: (context) => CatchLocalizedErrorScaffold(
            _initializationError!,
            onRetry: _retry,
          ),
        );
      } else {
        subtreeKey = ConsumerBootstrapScreen.bootKey;
        home = ConsumerBootScreen(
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
