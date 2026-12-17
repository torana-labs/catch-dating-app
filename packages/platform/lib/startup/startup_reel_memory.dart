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
final class SharedPreferencesStartupReelMemory implements StartupReelMemory {
  const SharedPreferencesStartupReelMemory();

  static const storageKey = 'catch_launch_reel_played_v1';

  @override
  Future<bool> hasPlayed() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getBool(storageKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> markPlayed() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(storageKey, true);
    } catch (_) {
      // The reel may play again next launch; nothing else depends on it.
    }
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
