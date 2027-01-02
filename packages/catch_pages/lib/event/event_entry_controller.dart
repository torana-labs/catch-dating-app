import 'dart:async';

import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_entry_controller.g.dart';

/// A booked guest's pair or team, and the one a link invited them to
/// ([invitedTo]). Every change answers with the new state, so nothing reads it
/// twice. [booked] is part of the key because a booking changes the answer.
@Riverpod(retry: _noEntryRetry)
class EventEntryController extends _$EventEntryController {
  // Keyed by the event, so what failed for one is not said for another.
  static final changeMutation = Mutation<void>();

  /// Opening the phone's share sheet with the team's link.
  static final shareMutation = Mutation<void>();

  final _writes = WritesInTurn<void>();

  EventEntryRepository get _entries => ref.read(eventEntryRepositoryProvider);

  @override
  Future<EventEntryView> build(
    String eventId, {
    required bool booked,
    String? invitedTo,
  }) =>
      ref.watch(eventEntryRepositoryProvider).view(eventId, entryId: invitedTo);

  /// An empty [name] gets a number from the server.
  Future<void> start(String name) {
    final trimmed = name.trim();
    return _change(
      'start $trimmed',
      () => _entries.start(eventId, name: trimmed.isEmpty ? null : trimmed),
    );
  }

  Future<void> join(String entryId) =>
      _change('join $entryId', () => _entries.join(eventId, entryId));

  Future<void> leave() => _change('leave', () => _entries.leave(eventId));

  Future<void> _change(
    String action,
    Future<EventEntryView> Function() change,
  ) => _writes.run(() => _runChange(change), action: action);

  Future<void> _runChange(Future<EventEntryView> Function() change) async {
    try {
      final next = await change();
      if (ref.mounted) state = AsyncData(next);
    } on Object {
      // A refusal usually means someone else changed it first.
      if (ref.mounted) ref.invalidateSelf();
      rethrow;
    }
  }
}

/// The section offers its own retry, and only when a link asked for it.
Duration? _noEntryRetry(int _, Object _) => null;
