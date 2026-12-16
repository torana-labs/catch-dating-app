// The guest Explore feed built from the shared discovery fixtures. It reads
// the guest feed's view model, so it lives with the guest catalog rather than
// in catch_test_support, which both apps import.

import 'package:catch_dating_app/explore/presentation/explore_feed_view_model.dart';
import 'package:catch_test_support/ui_captures/shared/member_discovery_fixtures.dart';

final memberDiscoveryItems = [
  for (final event in memberDiscoveryEvents)
    ExploreEventItem(
      event: event,
      organizer: memberDiscoveryOrganizers.firstWhere(
        (organizer) => organizer.id == event.organizerId,
      ),
      distanceFromUserKm: switch (event.id) {
        'event-discovery-long-table' => 2.4,
        'event-discovery-pickle-open' => 4.8,
        'event-discovery-weekend-walk' => 1.3,
        _ => 0.8,
      },
    ),
];
