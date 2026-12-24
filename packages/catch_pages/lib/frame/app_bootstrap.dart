import 'dart:async';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_account/domain/app_version_config.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/frame/brand_handoff_overlay.dart';
import 'package:catch_pages/frame/launch_bootstrap_screen.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:catch_platform/firebase/firebase_bootstrap.dart';
import 'package:catch_platform/firebase/firebase_options.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/pending_write_observer.dart';
import 'package:catch_platform/startup/native_splash.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_services.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

Future<void> runCatchApp({
  required AppRole appRole,
  required Widget app,
  AppEnvironment? environment,
  List<Override> rootOverrides = const [],
}) async {
  AppConfig.configureEntrypointRole(appRole);
  if (environment != null) {
    AppConfig.configureEntrypointEnvironment(environment);
  }

  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  registerCatchFontLicenses();
  NativeSplash.preserve(widgetsBinding: widgetsBinding);

  if (_usesAnimatedBootstrap(
    appRole: appRole,
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
  )) {
    // App Check must be active before Firebase sends anything. Until
    // activate() runs, the iOS plugin answers token requests with DeviceCheck,
    // which this project does not use: a signed-in launch then fails every
    // read. So Firebase and App Check start here, under the native splash,
    // before the boot screen's first frame, as the unanimated path always did.
    final firebaseCore = _startFirebaseWithAppCheck();
    // Hold until the start settles or the hold ends, whichever comes first.
    // Its outcome is not read here: initialize() awaits the same future under
    // the boot screen's startup cap, so a failure or a slow start still ends
    // on the launch error screen with its retry.
    await Future.any<void>([
      firebaseCore.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      Future<void>.delayed(startupFirebaseCoreHold),
    ]);
    final container = createCatchAppContainer(overrides: rootOverrides);
    _AppPackageInfo? appPackageInfo;
    final handoff = StartupBrandHandoff(
      variant: appRole.isHost
          ? CatchBrandReelVariant.host
          : CatchBrandReelVariant.wordmark,
    );
    runApp(
      UncontrolledProviderScope(
        container: container,
        child: _CatchProviderContainerOwner(
          container: container,
          child: LaunchBootstrapScreen(
            handoff: handoff,
            initialize: () async {
              appPackageInfo = await _initializeCatchServices(
                container: container,
                firebaseCore: firebaseCore,
                preloadAppPackageInfo: true,
              );
            },
            initializedAppBuilder: (_) => ProviderScope(
              overrides: [
                if (appPackageInfo != null)
                  appPackageInfoProvider.overrideWith((ref) => appPackageInfo!),
              ],
              child: StartupAnimationScope(
                handoff: handoff,
                child: BrandHandoffOverlay(handoff: handoff, child: app),
              ),
            ),
            onNativeSplashReady: NativeSplash.remove,
            onInitializationError: (error, stackTrace) {
              try {
                container
                    .read(errorLoggerProvider)
                    .logError(
                      error,
                      stackTrace,
                      reason: 'App startup initialization failed',
                    );
              } catch (reportingError) {
                // Firebase itself may be the failed startup dependency.
                debugPrint(
                  'App startup failure: $error; '
                  'error reporting unavailable: $reportingError',
                );
              }
            },
          ),
        ),
      ),
    );
    return;
  }

  final container = createCatchAppContainer(overrides: rootOverrides);
  await _initializeCatchServices(
    container: container,
    firebaseCore: _startFirebaseWithAppCheck(),
    preloadAppPackageInfo: false,
  );
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: _CatchProviderContainerOwner(
        container: container,
        child: StartupAnimationScope(
          handoff: StartupBrandHandoff(),
          child: app,
        ),
      ),
    ),
  );
}

/// Creates the provider root used by both animated and standard app startup.
@visibleForTesting
ProviderContainer createCatchAppContainer({
  List<Override> overrides = const [],
}) => ProviderContainer(
  overrides: overrides,
  observers: [
    _asyncErrorLogger(),
    FailedReadRecorder(),
    PendingWriteObserver(),
  ],
  retry: catchProviderRetry,
);

AsyncErrorLogger _asyncErrorLogger() {
  return AsyncErrorLogger(
    onBackendOperationFailed:
        (
          container, {
          required BackendErrorContext context,
          required String errorCode,
          required bool retryable,
          required AppErrorSeverity severity,
        }) {
          container
              .read(appAnalyticsProvider)
              .logBackendOperationFailed(
                context: context,
                errorCode: errorCode,
                retryable: retryable,
                severity: severity,
              );
        },
  );
}

typedef _AppPackageInfo = ({String version, String buildNumber});

Future<_AppPackageInfo?> _initializeCatchServices({
  required ProviderContainer container,
  required Future<void> firebaseCore,
  required bool preloadAppPackageInfo,
}) async {
  await _lockDeviceOrientation();
  final remoteConfigError = await _initializeFirebaseServices(firebaseCore);

  final errorLogger = container.read(errorLoggerProvider);
  await errorLogger.initialize();
  final analytics = container.read(appAnalyticsProvider);
  await analytics.initialize();
  if (remoteConfigError != null) {
    errorLogger.logError(
      remoteConfigError.$1,
      remoteConfigError.$2,
      reason:
          'Remote Config fetchAndActivate failed at startup; the '
          'force-update gate is running on bundled defaults.',
    );
  }
  _emitObservabilitySmokeIfRequested(errorLogger, analytics);

  _registerErrorHandlers(errorLogger);

  return preloadAppPackageInfo ? await readAppPackageInfo() : null;
}

class _CatchProviderContainerOwner extends StatefulWidget {
  const _CatchProviderContainerOwner({
    required this.container,
    required this.child,
  });

  final ProviderContainer container;
  final Widget child;

  @override
  State<_CatchProviderContainerOwner> createState() =>
      _CatchProviderContainerOwnerState();
}

class _CatchProviderContainerOwnerState
    extends State<_CatchProviderContainerOwner> {
  @override
  void didUpdateWidget(covariant _CatchProviderContainerOwner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.container != widget.container) {
      oldWidget.container.dispose();
    }
  }

  @override
  void dispose() {
    widget.container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

@visibleForTesting
bool usesAnimatedBootstrap({
  required AppRole appRole,
  required bool isWeb,
  required TargetPlatform platform,
}) {
  return _usesAnimatedBootstrap(
    appRole: appRole,
    isWeb: isWeb,
    platform: platform,
  );
}

bool _usesAnimatedBootstrap({
  required AppRole appRole,
  required bool isWeb,
  required TargetPlatform platform,
}) {
  if (isWeb) return false;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
}

void _emitObservabilitySmokeIfRequested(
  ErrorLogger errorLogger,
  AppAnalytics analytics,
) {
  if (!AppConfig.emitObservabilitySmokeEvent) return;

  errorLogger.logError(
    StateError('observability_smoke_event'),
    StackTrace.current,
    reason: 'Observability smoke event',
  );
  analytics.logEvent(AnalyticsEvents.observabilitySmoke);
}

Future<void> _lockDeviceOrientation() {
  return SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
}

/// Starts the default Firebase app, points it at the emulators when asked,
/// and activates App Check, with nothing else in between.
///
/// Firebase's native SDKs may ask for an App Check token as soon as the app
/// exists (a signed-in session refreshes its ID token at once). Until
/// activate() runs, the iOS plugin serves those requests with DeviceCheck,
/// which this project does not use. So nothing else starts until this ends.
Future<void> _startFirebaseWithAppCheck() =>
    _firebaseStartup = _startFirebaseWithAppCheckOnce();

Future<void>? _firebaseStartup;

/// This launch's Firebase start, through App Check's activate(), once
/// [runCatchApp] has begun it; null before then.
///
/// The App Check provider probe (each app's
/// `integration_test/app_check_provider_probe.dart`) awaits it so that it
/// forces token requests only after activate(), as the app's own reads do.
@visibleForTesting
Future<void>? get firebaseStartupForTesting => _firebaseStartup;

Future<void> _startFirebaseWithAppCheckOnce() async {
  await _initializeDefaultFirebaseApp();
  if (AppConfig.useFirebaseEmulators) {
    final host = AppConfig.firebaseEmulatorHost;
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    useFirestoreEmulator(host);
    await FirebaseStorage.instance.useStorageEmulator(host, 9199);
    FirebaseFunctions.instanceFor(
      region: firebaseFunctionsRegion,
    ).useFunctionsEmulator(host, 5001);
  }
  await activateFirebaseAppCheck();
}

/// Finishes Firebase startup once [firebaseCore] (from
/// [_startFirebaseWithAppCheck]) has completed. Returns the Remote Config
/// fetch failure (error, stack) when the initial fetch fails, or null. See
/// [initializeRemoteConfig].
Future<(Object, StackTrace)?> _initializeFirebaseServices(
  Future<void> firebaseCore,
) async {
  await firebaseCore;
  await _configureFirebaseAuthTestingSettings();
  await _debugSignOutOnStartIfRequested();

  enableFirestoreOfflinePersistence();

  final remoteConfigError = await initializeRemoteConfig(
    kAppVersionConfigDefaults,
  );

  if (AppConfig.supportsPushMessagingOnCurrentPlatform) {
    registerFirebaseMessagingBackgroundHandler();
  }

  return remoteConfigError;
}

Future<void> _initializeDefaultFirebaseApp() async {
  final demoProject = AppConfig.firebaseEmulatorProjectId;
  if (demoProject.isNotEmpty &&
      (!AppConfig.useFirebaseEmulators ||
          !demoProject.startsWith('demo-') ||
          !kIsWeb ||
          AppConfig.environment != AppEnvironment.dev)) {
    throw StateError(
      'An isolated Firebase demo project requires the local web target.',
    );
  }
  if (_hasDefaultFirebaseApp()) {
    if (demoProject.isNotEmpty &&
        Firebase.app().options.projectId != demoProject) {
      throw StateError(
        'The existing Firebase app is not the requested demo project.',
      );
    }
    return;
  }

  try {
    await Firebase.initializeApp(
      options: demoProject.isEmpty
          ? DefaultFirebaseOptions.currentPlatform
          : FirebaseOptions(
              apiKey: 'demo-api-key',
              appId: '1:1234567890:web:0000000000000000000000',
              messagingSenderId: '1234567890',
              projectId: demoProject,
              storageBucket: '$demoProject.appspot.com',
            ),
    );
  } catch (error) {
    if (isDuplicateFirebaseAppError(error) &&
        _hasDefaultFirebaseApp() &&
        (demoProject.isEmpty ||
            Firebase.app().options.projectId == demoProject)) {
      return;
    }
    rethrow;
  }
}

bool _hasDefaultFirebaseApp() {
  // The web app lookup requires the JS SDK to have loaded. The app inventory
  // is safe before initialization and also distinguishes named secondary apps.
  return Firebase.apps.any((app) => app.name == '[DEFAULT]');
}

Future<void> _configureFirebaseAuthTestingSettings() async {
  if (!AppConfig.disableAuthAppVerificationForTesting) return;
  if (!AppConfig.shouldDisableAuthAppVerificationForTesting) {
    throw StateError(
      'DISABLE_AUTH_APP_VERIFICATION_FOR_TESTING is only allowed for '
      'non-production non-release builds.',
    );
  }
  debugPrint('Firebase Auth app verification disabled for testing.');
  await FirebaseAuth.instance.setSettings(
    appVerificationDisabledForTesting: true,
  );
}

Future<void> _debugSignOutOnStartIfRequested() async {
  if (!AppConfig.debugSignOutOnStart) return;
  if (!AppConfig.shouldDebugSignOutOnStart) {
    throw StateError(
      'DEBUG_SIGN_OUT_ON_START is only allowed for non-release builds.',
    );
  }
  debugPrint('Firebase Auth debug sign-out requested at startup.');
  await FirebaseAuth.instance.signOut();
}

/// Hooks into Flutter's error reporting pipeline so uncaught errors are
/// logged and sent to Crashlytics in production release builds.
void _registerErrorHandlers(ErrorLogger errorLogger) {
  // Flutter framework errors (widget build failures, layout overflow, etc.)
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    errorLogger.logFlutterError(details, fatal: true);
  };

  // Errors from the underlying platform / Dart isolate
  PlatformDispatcher.instance.onError = (error, stack) {
    // A write's button rarely waits for it, so a refused one ends up here.
    errorLogger.logError(error, stack, fatal: !isFailedWrite(error));
    return true;
  };

  // Widget build failures should still look like Catch. Debug builds keep the
  // useful framework details, but the raw Flutter red screen should not leak
  // into the product shell.
  ErrorWidget.builder = (details) => Builder(
    builder: (context) => CatchFrameworkErrorState(
      copy: catchFrameworkErrorCopy(context.l10n),
      details: details,
    ),
  );
}
