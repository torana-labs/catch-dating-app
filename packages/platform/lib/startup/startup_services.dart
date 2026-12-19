import 'dart:async';

import 'package:catch_platform/app_config.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

// The startup calls into App Check, Remote Config and the platform package
// info, kept here so the app bootstrap never imports those plugins.

/// How long the animated launch holds its first frame for Firebase and App
/// Check. Past this the boot screen starts anyway and startup waits for them
/// under its own cap.
const startupFirebaseCoreHold = Duration(seconds: 5);

/// Returns the fetch failure (error, stack) when the initial Remote Config
/// fetch fails, or null on success. The caller logs it once [ErrorLogger] is
/// ready — the app still boots on bundled [defaults] either way.
Future<(Object, StackTrace)?> initializeRemoteConfig(
  Map<String, dynamic> defaults,
) async {
  final remoteConfig = FirebaseRemoteConfig.instance;
  await remoteConfig.setConfigSettings(
    RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: AppConfig.remoteConfigMinimumFetchInterval,
    ),
  );
  await remoteConfig.setDefaults(defaults);
  if (AppConfig.useFirebaseEmulators) return null;
  try {
    await remoteConfig.fetchAndActivate();
    return null;
  } catch (error, stackTrace) {
    // Fetch failed — bundled defaults serve the force-update gate. Return the
    // failure so a real misconfig (bad RC template, App Check block, project
    // mismatch) is visible in Crashlytics instead of silently swallowed.
    return (error, stackTrace);
  }
}

/// Activates App Check with the debug or production providers this build
/// asks for, and warms a debug token when the debug provider is on.
Future<void> activateFirebaseAppCheck() async {
  if (AppConfig.useFirebaseEmulators &&
      AppConfig.firebaseEmulatorProjectId.isNotEmpty) {
    return;
  }
  final debugToken = AppConfig.firebaseAppCheckDebugToken.trim();
  final debugTokenOrNull = debugToken.isEmpty ? null : debugToken;
  final useDebugProvider =
      AppConfig.useFirebaseAppCheckDebugProvider ||
      AppConfig.useFirebaseEmulators;
  final useWebDebugProvider = kDebugMode || useDebugProvider;
  final useAndroidDebugProvider = kDebugMode || useDebugProvider;
  final useAppleDebugProvider = useDebugProvider;

  debugPrint('── App Check init ──');
  debugPrint('  kDebugMode: $kDebugMode');
  debugPrint('  debugToken configured: ${debugToken.isNotEmpty}');
  debugPrint('  forceDebugProvider: $useDebugProvider');
  debugPrint('  useAppleDebugProvider: $useAppleDebugProvider');

  if (kIsWeb) {
    final siteKey = AppConfig.firebaseAppCheckWebRecaptchaEnterpriseSiteKey
        .trim();
    if (useWebDebugProvider) {
      debugPrint(
        debugToken.isEmpty
            ? 'WARNING: Debug provider active but no FIREBASE_APP_CHECK_DEBUG_TOKEN set.'
            : 'Using WebDebugProvider with configured token.',
      );
      await FirebaseAppCheck.instance.activate(
        providerWeb: WebDebugProvider(debugToken: debugTokenOrNull),
      );
    } else if (siteKey.isNotEmpty) {
      await FirebaseAppCheck.instance.activate(
        providerWeb: ReCaptchaEnterpriseProvider(siteKey),
      );
    } else {
      debugPrint(
        'WARNING: Web App Check has no debug token and no ReCaptcha site key '
        'configured. App Check enforcement is silently disabled — all '
        'App Check-protected services (Firestore, Auth, Functions) are '
        'unprotected on web.',
      );
    }
    return;
  }

  if ((useAndroidDebugProvider || useAppleDebugProvider) &&
      debugToken.isEmpty) {
    debugPrint(
      'WARNING: Debug App Check provider active on iOS/Android but no '
      'FIREBASE_APP_CHECK_DEBUG_TOKEN env var is set. A random token will be '
      'generated and printed. It must be registered in Firebase Console '
      '(App Check > Manage debug tokens) and re-exported, or all App Check-'
      'protected services (Firestore, Auth, Functions) will fail with 403.',
    );
  }

  await FirebaseAppCheck.instance.activate(
    providerAndroid: useAndroidDebugProvider
        ? AndroidDebugProvider(debugToken: debugTokenOrNull)
        : const AndroidPlayIntegrityProvider(),
    providerApple: useAppleDebugProvider
        ? AppleDebugProvider(debugToken: debugTokenOrNull)
        : const AppleAppAttestProvider(),
  );
  if (useDebugProvider) {
    unawaited(_warmUpFirebaseAppCheckDebugToken());
  }
}

Future<void> _warmUpFirebaseAppCheckDebugToken() async {
  try {
    await FirebaseAppCheck.instance
        .getToken(true)
        .timeout(const Duration(seconds: 8));
  } catch (error) {
    debugPrint('Firebase App Check debug token warmup failed: $error');
  }
}

/// This build's version and build number.
Future<({String version, String buildNumber})> readAppPackageInfo() async {
  final packageInfo = await PackageInfo.fromPlatform();
  return (version: packageInfo.version, buildNumber: packageInfo.buildNumber);
}
