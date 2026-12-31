import 'package:catch_events/domain/private_event_setup_basics.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';

const seriesFixtureId = 'series-trivia';

/// Three more Tuesdays of a weekly event, none published yet.
final seriesFixtureDates = [
  for (final (id, date) in const [
    ('week-1', '2026-11-10'),
    ('week-2', '2026-11-17'),
    ('week-3', '2026-11-24'),
  ])
    PrivateEventSetupInventoryItem(
      eventId: id,
      name: 'Tuesday Trivia Night',
      city: const EventSetupCity(
        cityId: 'in-mh-mumbai',
        marketId: 'in-mh-mumbai',
      ),
      localDate: date,
      localStartTime: '19:30',
      timezone: 'Asia/Kolkata',
      startTimeMillis: DateTime.parse(
        '${date}T19:30:00+05:30',
      ).millisecondsSinceEpoch,
      setupRevision: 1,
      detailsConfigured: false,
      seriesId: seriesFixtureId,
    ),
];
