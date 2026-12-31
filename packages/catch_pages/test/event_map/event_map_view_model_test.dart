import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_pages/event_map/event_map_view_model.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventMapViewModel', () {
    test('an event without a starting point has no pin', () {
      final unpinned =
          buildEvent(
            id: 'unpinned',
            startTime: DateTime(2026, 1, 3, 7),
          ).copyWith(
            meetingLocation: null,
            startingPointLat: null,
            startingPointLng: null,
          );

      expect(
        () => EventMapItem(event: unpinned, status: EventTileStatus.open),
        throwsArgumentError,
      );
      final viewModel = EventMapViewModel(
        events: [unpinned],
        pinnedEvents: const [],
      );
      expect(viewModel.effectiveItems, isEmpty);
      expect(viewModel.effectivePinnedItems, isEmpty);
      expect(viewModel.isEmpty, isTrue);
    });

    test('a pin says its format and day unless the map names it', () {
      final event = buildEvent(
        id: 'labelled',
        startTime: DateTime(2026, 1, 2, 7),
        startingPointLat: 19.0,
        startingPointLng: 72.8,
      );

      expect(
        EventMapItem(event: event, status: EventTileStatus.open).pinLabel,
        'Social run · Fri',
      );
      expect(
        EventMapItem(
          event: event,
          status: EventTileStatus.open,
          pinLabel: 'Carter Road gate',
        ).pinLabel,
        'Carter Road gate',
      );
    });
  });
}
