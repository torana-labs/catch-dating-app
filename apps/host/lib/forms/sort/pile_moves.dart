import 'dart:async';

import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_tokens/catch_tokens.dart';

/// Moves between piles that this phone has made and the list may not show
/// yet. A move shows at once, goes back when the server refuses it, and is
/// let go once the live list has had time to catch up.
class HostPileMoves {
  HostPileMoves(this._changed);

  final void Function() _changed;
  final Map<String, HostApplicationPile?> _moves = {};
  final Map<String, int> _saving = {};
  final Set<Timer> _timers = {};

  /// Where each moved person is now.
  Map<String, HostApplicationPile?> get current => Map.unmodifiable(_moves);

  /// Shows [piles], saves them with [send], and puts back everyone the server
  /// did not answer [saved] for. Those are answered, with why. [before] is
  /// where they were. [live] is false when nothing will read the list again,
  /// so the moves must stay.
  Future<Map<String, O>> run<O>(
    Map<String, HostApplicationPile?> piles, {
    required Map<String, HostApplicationPile?> before,
    required Future<Map<String, O>> Function() send,
    required O saved,
    bool live = true,
  }) async {
    if (piles.isEmpty) return const {};
    for (final id in piles.keys) {
      _saving[id] = (_saving[id] ?? 0) + 1;
    }
    _moves.addAll(piles);
    _changed();
    try {
      final outcomes = await send();
      final refused = {
        for (final MapEntry(:key, :value) in outcomes.entries)
          if (value != saved) key: value,
      };
      _settle(piles.keys, {
        for (final id in refused.keys) id: before[id],
      }, live: live);
      return refused;
    } on Object {
      _settle(piles.keys, before, live: live);
      rethrow;
    }
  }

  /// Lets go of every move the list shows by now, or whose person left it.
  void follow(Map<String, HostApplicationPile?> listed) => _moves.removeWhere(
    (id, pile) =>
        !_saving.containsKey(id) &&
        (!listed.containsKey(id) || listed[id] == pile),
  );

  /// The save of [ids] is over; those in [back] go back to their pile.
  void _settle(
    Iterable<String> ids,
    Map<String, HostApplicationPile?> back, {
    required bool live,
  }) {
    for (final id in ids) {
      final left = (_saving[id] ?? 1) - 1;
      if (left > 0) {
        _saving[id] = left;
        continue;
      }
      _saving.remove(id);
      if (back.containsKey(id)) _moves[id] = back[id];
    }
    _changed();
    if (!live) return;
    late final Timer timer;
    timer = Timer(CatchMotion.hostSortSettle, () {
      _timers.remove(timer);
      for (final id in ids) {
        if (!_saving.containsKey(id)) _moves.remove(id);
      }
      _changed();
    });
    _timers.add(timer);
  }

  /// Stops the timers, for a page that closed or read its list again.
  void stop() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }
}
