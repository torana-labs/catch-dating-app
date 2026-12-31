import 'package:catch_events/events.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/pile_moves.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'request_sort_controller.g.dart';

/// Where this phone has just put people who asked to join one event, before
/// the guest list shows it. The team shares the piles, and nobody is told.
@riverpod
class HostEventRequestSortController extends _$HostEventRequestSortController {
  late final HostPileMoves _moves = HostPileMoves(() {
    if (ref.mounted) state = _moves.current;
  });

  @override
  Map<String, HostApplicationPile?> build(String eventId) {
    ref.onDispose(_moves.stop);
    return const {};
  }

  /// Puts each guest in their pile, null for back to sort. They move at once,
  /// and go back to [before] if the server does not have them. Answers those
  /// it did not save, and why.
  Future<Map<String, HostApplicationSortOutcome>> move(
    Map<String, HostApplicationPile?> piles, {
    required Map<String, HostApplicationPile?> before,
  }) => _moves.run(
    piles,
    before: before,
    saved: HostApplicationSortOutcome.saved,
    send: () async {
      final outcomes = await ref
          .read(eventRepositoryProvider)
          .sortRequests(
            eventId: eventId,
            piles: {
              for (final MapEntry(:key, :value) in piles.entries)
                key: value == null ? null : eventRequestPile(value),
            },
          );
      return {
        for (final MapEntry(:key, :value) in outcomes.entries)
          key: switch (value) {
            EventRequestSortOutcome.saved => HostApplicationSortOutcome.saved,
            EventRequestSortOutcome.decided =>
              HostApplicationSortOutcome.decided,
            EventRequestSortOutcome.unavailable =>
              HostApplicationSortOutcome.unavailable,
          },
      };
    },
  );
}

/// The Host's one set of piles as the event keeps them, and back.
EventRequestPile eventRequestPile(HostApplicationPile pile) => switch (pile) {
  HostApplicationPile.letIn => EventRequestPile.letIn,
  HostApplicationPile.maybe => EventRequestPile.maybe,
  HostApplicationPile.notNow => EventRequestPile.notNow,
};

HostApplicationPile? hostRequestPile(EventRequestPile? pile) => switch (pile) {
  EventRequestPile.letIn => HostApplicationPile.letIn,
  EventRequestPile.maybe => HostApplicationPile.maybe,
  EventRequestPile.notNow => HostApplicationPile.notNow,
  null => null,
};
