import 'package:catch_events/domain/event_series_publication.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads each date’s outcome, and one it does not know as failed', () {
    final outcomes = eventSeriesDateOutcomes({
      'seriesId': 'weekly',
      'events': [
        {'eventId': 'one', 'outcome': 'published'},
        {'eventId': 'two', 'outcome': 'overlaps'},
        {'eventId': 'three', 'outcome': 'somethingNew'},
      ],
    });
    expect(outcomes, {
      'one': EventSeriesDateOutcome.published,
      'two': EventSeriesDateOutcome.overlaps,
      'three': EventSeriesDateOutcome.failed,
    });
    expect(() => eventSeriesDateOutcomes({'events': 3}), throwsFormatException);
    expect(
      () => eventSeriesDateOutcomes({
        'events': [
          {'eventId': 'one'},
        ],
      }),
      throwsFormatException,
    );
  });
}
