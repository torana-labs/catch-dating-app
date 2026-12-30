import 'dart:async';

import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether this device has played the launch reel.
///
/// The reel plays once, on the first launch; every launch after opens on the
/// launch screen's still stack. A failed read counts as played, so a broken
/// store never holds a returning person through the reel.
abstract interface class StartupReelMemory {
  Future<bool> hasPlayed();
  Future<void> markPlayed();
}

/// [StartupReelMemory] on the device's shared preferences.
///
/// A store failure never stops the launch: it is logged, and a read that
/// fails or takes longer than [readTimeout] counts as played.
///
/// The boot screen asks while Firebase is still starting, so this never
/// builds the app's default [ErrorLogger] up front: in a release build that
/// logger reads Crashlytics, which throws until Firebase is ready. Building
/// it as an argument here once stopped every Consumer cold start on the
/// still launch frame.
final class SharedPreferencesStartupReelMemory implements StartupReelMemory {
  const SharedPreferencesStartupReelMemory({
    this.errorLogger,
    this.readTimeout = const Duration(seconds: 2),
  });

  static const storageKey = 'catch_launch_reel_played_v1';

  /// Where store failures go; when null, the app's default logger, built
  /// only once there is a failure to log.
  final ErrorLogger? errorLogger;

  /// How long the read may take before the launch goes on without it.
  final Duration readTimeout;

  static const _readContext = AppErrorContext(
    operation: AppOperation.localPersistence,
    action: 'read whether the launch reel played',
    resource: 'shared_preferences',
  );

  static const _writeContext = AppErrorContext(
    operation: AppOperation.localPersistence,
    action: 'record that the launch reel played',
    resource: 'shared_preferences',
  );

  @override
  Future<bool> hasPlayed() async {
    try {
      return await withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance().timeout(
          readTimeout,
        );
        return preferences.getBool(storageKey) ?? false;
      }, context: _readContext);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, _readContext);
      return true;
    }
  }

  @override
  Future<void> markPlayed() async {
    try {
      await withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setBool(storageKey, true);
      }, context: _writeContext);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, _writeContext);
    }
  }

  /// Reports a store failure to [errorLogger], or else through Flutter's
  /// error channel: the console until startup registers the app's handlers,
  /// Crashlytics after. The app's own logger is never built here, since in a
  /// release build it reads Crashlytics, which throws until Firebase is
  /// ready.
  void _reportError(
    Object error,
    StackTrace stackTrace,
    AppErrorContext context,
  ) {
    final logger = errorLogger;
    if (logger != null) {
      logAppError(
        error,
        stackTrace: stackTrace,
        context: context,
        logError: logger,
      );
      return;
    }
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'launch reel memory',
        context: ErrorDescription('while trying to ${context.action}'),
      ),
    );
  }
}

/// [StartupReelMemory] held in memory, for previews and tests.
///
/// @internal The memory tests and the gallery start with.
final class InMemoryStartupReelMemory implements StartupReelMemory {
  InMemoryStartupReelMemory({this.played = false});

  bool played;

  @override
  Future<bool> hasPlayed() async => played;

  @override
  Future<void> markPlayed() async => played = true;
}
