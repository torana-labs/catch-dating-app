import 'dart:async';

import 'package:catch_dating_app/pages/frame/app_bootstrap.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The App Check provider check: an iOS simulator test that starts an app the
/// real way and proves its App Check tokens come from the native
/// `OutmoreAppCheckProviderFactory` in the app's `AppDelegate.swift`.
///
/// On 18 Dec 2026 a Flutter upgrade changed native startup so that Firebase
/// created its App Check instance with a default provider (DeviceCheck, which
/// this project does not use) before Dart's `FirebaseAppCheck.activate()` ran,
/// and every read was refused. The factory set first thing in
/// `didFinishLaunching` fixes that. This check fails when that line goes, or
/// when a Flutter or Firebase upgrade moves the App Check instance's creation
/// outside it.
///
/// On a simulator the factory returns `OutmoreSimulatorAppCheckProvider`,
/// which counts the token requests it serves and reports the count (never a
/// token) on the `outmore/app_check_probe` channel. After [launchApp]'s
/// Firebase start, including activate(), the check forces a token refresh
/// from Dart, as the app's own reads would, and requires that count to rise.
/// The refresh itself may fail: a CI simulator's debug token is not
/// registered in Firebase. What matters is which provider was asked.
///
/// Run it with `tool/ci/ios_app_check_provider_check.sh`.
void defineAppCheckProviderCheck({required Future<void> Function() launchApp}) {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'App Check tokens come from the native provider factory',
    (tester) async {
      await launchApp();
      final firebaseStartup = firebaseStartupForTesting;
      expect(
        firebaseStartup,
        isNotNull,
        reason: 'The app did not start Firebase through runCatchApp.',
      );
      await firebaseStartup!.timeout(const Duration(minutes: 1));

      final before = await _tokenRequestsServed();
      try {
        await FirebaseAppCheck.instance
            .getToken(true)
            .timeout(const Duration(seconds: 45));
      } on Object catch (error) {
        // Only the error's type: its message is not needed to decide.
        debugPrint(
          'App Check provider check: the forced refresh ended with '
          '${error.runtimeType}; an unregistered debug token is expected '
          'to be refused.',
        );
      }
      final after = await _tokenRequestsServed();

      expect(
        after,
        greaterThan(before),
        reason:
            'A forced App Check token refresh after activate() did not reach '
            'OutmoreSimulatorAppCheckProvider, so the App Check instance in '
            'use was not made by OutmoreAppCheckProviderFactory. Check that '
            "AppDelegate's didFinishLaunching still calls "
            'AppCheck.setAppCheckProviderFactory first, and whether a Flutter '
            'or Firebase upgrade now creates the App Check instance before '
            'it. A device build would use DeviceCheck and every Firestore '
            'read would be refused.',
      );
    },
    skip: defaultTargetPlatform != TargetPlatform.iOS,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

const _probe = MethodChannel('outmore/app_check_probe');

Future<int> _tokenRequestsServed() async {
  final served = await _probe.invokeMethod<int>('tokenRequestsServed');
  if (served == null) {
    throw StateError('outmore/app_check_probe returned no count.');
  }
  return served;
}
