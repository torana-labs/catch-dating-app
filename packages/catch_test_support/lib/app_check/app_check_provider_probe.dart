import 'dart:convert';
import 'dart:io';

import 'package:catch_dating_app/pages/frame/app_bootstrap.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/services.dart';

/// The file, in the app's temporary directory, where the probe writes what it
/// saw. `tool/ci/ios_app_check_provider_check.sh` reads it from the
/// simulator's app container.
const appCheckProviderProbeResultFile = 'app_check_provider_probe.json';

/// The App Check provider probe: starts an app the real way and records
/// whether its App Check tokens come from the native
/// `OutmoreAppCheckProviderFactory` in the app's `AppDelegate.swift`.
///
/// On 18 Dec 2026 a Flutter upgrade changed native startup so that Firebase
/// made its App Check instance with a default provider (DeviceCheck, which
/// this project does not use) before Dart's `FirebaseAppCheck.activate()` ran,
/// and every read was refused. The factory set first thing in
/// `didFinishLaunching` fixes that. The check fails when that line goes, or
/// when a Flutter or Firebase upgrade moves the App Check instance's creation
/// outside it.
///
/// On a simulator the factory returns `OutmoreSimulatorAppCheckProvider`,
/// which counts the token requests it serves and reports the count (never a
/// token) on the `outmore/app_check_probe` channel. Firebase keeps one App
/// Check instance per app and fixes its provider when it makes it, so any
/// served request means the instance in use came from the factory; without
/// the factory the count stays at zero. After [launchApp]'s Firebase start,
/// through activate(), the probe also forces a refresh and a limited-use
/// token from Dart, as the app's own reads would, and records the count
/// before and after. Those may fail and may not reach the provider: a CI
/// simulator's debug token is not registered in Firebase, and the SDK backs
/// off after the first failed exchange. The script passes the check when
/// the final count is above zero.
///
/// It is an app entrypoint, not a `flutter test` suite: the script builds it
/// as a debug simulator app, launches it with `simctl` and reads the result
/// file, so no test harness or debug connection is involved.
Future<void> runAppCheckProviderProbe({
  required Future<void> Function() launchApp,
}) async {
  final result = <String, Object?>{};
  try {
    _say('launching the app');
    await launchApp();
    final firebaseStartup = firebaseStartupForTesting;
    if (firebaseStartup == null) {
      throw StateError('The app did not start Firebase through runCatchApp.');
    }
    _say('waiting for Firebase and App Check to start');
    await firebaseStartup.timeout(const Duration(minutes: 1));
    result['before'] = await _tokenRequestsServed();
    _say('forcing a refresh');
    try {
      await FirebaseAppCheck.instance
          .getToken(true)
          .timeout(const Duration(seconds: 45));
      result['refresh'] = 'served';
    } on Object catch (error) {
      // Only the error's type: its message is not needed to decide.
      result['refresh'] = 'failed with ${error.runtimeType}';
    }
    // A limited-use token skips the cache; it may still be held back by the
    // SDK's backoff after the failed exchange above.
    try {
      await FirebaseAppCheck.instance.getLimitedUseToken().timeout(
        const Duration(seconds: 45),
      );
      result['limitedUse'] = 'served';
    } on Object catch (error) {
      result['limitedUse'] = 'failed with ${error.runtimeType}';
    }
    result['after'] = await _tokenRequestsServed();
  } on Object catch (error) {
    // No token reaches here: the refresh's own outcome is caught above.
    final description = '$error';
    result['error'] = description.length > 300
        ? description.substring(0, 300)
        : description;
  }
  final encoded = jsonEncode(result);
  // The script reads the file, or this line from the app's log.
  _say('result $encoded');
  try {
    await File(
      '${Directory.systemTemp.path}/$appCheckProviderProbeResultFile',
    ).writeAsString(encoded, flush: true);
  } on Object catch (error) {
    _say('could not write the result file: ${error.runtimeType}');
  }
}

void _say(String message) {
  // print, not debugPrint: the app may replace debugPrint.
  // ignore: avoid_print
  print('App Check provider probe: $message');
}

const _probe = MethodChannel('outmore/app_check_probe');

Future<int> _tokenRequestsServed() async {
  final served = await _probe.invokeMethod<int>('tokenRequestsServed');
  if (served == null) {
    throw StateError('outmore/app_check_probe returned no count.');
  }
  return served;
}
