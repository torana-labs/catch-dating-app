import 'package:catch_platform/errors/app_error_context.dart';
import 'package:catch_platform/errors/error_logger.dart';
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
/// A store failure never stops the launch: it is logged, and a failed read
/// counts as played.
final class SharedPreferencesStartupReelMemory implements StartupReelMemory {
  const SharedPreferencesStartupReelMemory({this.errorLogger});

  static const storageKey = 'catch_launch_reel_played_v1';

  /// Where store failures go; the app's default logger when null.
  final ErrorLogger? errorLogger;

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
    var played = true;
    await runLoggingAppErrors(
      () => withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance();
        played = preferences.getBool(storageKey) ?? false;
      }, context: _readContext),
      context: _readContext,
      logError: errorLogger ?? ErrorLogger(),
    );
    return played;
  }

  @override
  Future<void> markPlayed() async {
    await runLoggingAppErrors(
      () => withAppErrorContext(() async {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setBool(storageKey, true);
      }, context: _writeContext),
      context: _writeContext,
      logError: errorLogger ?? ErrorLogger(),
    );
  }
}

/// [StartupReelMemory] held in memory, for previews and tests.
final class InMemoryStartupReelMemory implements StartupReelMemory {
  InMemoryStartupReelMemory({this.played = false});

  bool played;

  @override
  Future<bool> hasPlayed() async => played;

  @override
  Future<void> markPlayed() async => played = true;
}
