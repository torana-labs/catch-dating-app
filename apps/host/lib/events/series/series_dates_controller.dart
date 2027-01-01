import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event_series_publication.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/events/series/series_dates_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'series_dates_controller.g.dart';

/// Publishes the drafts of one weekly series. It keeps itself alive until
/// every date has a result, whether or not the sheet is still open.
@riverpod
class HostSeriesDatesController extends _$HostSeriesDatesController {
  @override
  HostSeriesDatesState build({
    required String organizerId,
    required String seriesId,
  }) => const HostSeriesDatesState();

  Future<void> publish(List<String> eventIds) async {
    if (state.sending || eventIds.isEmpty) return;
    final open = ref.keepAlive();
    final repository = ref.read(privateEventSetupTimelineRepositoryProvider);
    final outcomes = {...state.outcomes}
      ..removeWhere((id, _) => eventIds.contains(id));
    void show({required bool sending}) => state = HostSeriesDatesState(
      sending: sending,
      outcomes: Map.unmodifiable(outcomes),
    );
    show(sending: true);
    const limit = PrivateEventSetupRepository.seriesPublishLimit;
    for (var start = 0; start < eventIds.length; start += limit) {
      final lot = eventIds.skip(start).take(limit).toList();
      try {
        outcomes.addAll(
          await repository.publishSeries(
            organizerId: organizerId,
            seriesId: seriesId,
            eventIds: lot,
          ),
        );
      } on Object {
        // Shown on each of them, with a way to send them again. A date that
        // went through before the answer was lost says it is published then.
        for (final id in lot) {
          outcomes[id] = EventSeriesDateOutcome.failed;
        }
      }
    }
    show(sending: false);
    open.close();
  }

  /// Puts the result away.
  void clear() {
    if (!state.sending) state = const HostSeriesDatesState();
  }
}
