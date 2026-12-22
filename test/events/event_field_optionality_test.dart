import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('event-local time uses stored zone and preserves legacy fallback', () {
    final instant = DateTime.utc(2026, 10, 16, 20);
    final event = buildEvent().copyWith(
      startTime: instant,
      eventTimezone: 'Asia/Kolkata',
    );
    expect(event.localStartTime.day, 17);
    expect(event.localStartTime.hour, 1);
    expect(event.localStartTime.minute, 30);
    expect(event.copyWith(eventTimezone: null).localStartTime, instant);
  });

  test('cancellation reason is rendered only for a cancelled event', () {
    final event = buildEvent().copyWith(
      status: EventLifecycleStatus.cancelled,
      cancellationReason: 'Heavy rain',
    );
    List<String> notesFor(Event event) => [
      for (final note in eventPageStateFrom(
        page: buildEventPage(event),
        event: event,
        l10n: AppLocalizationsEn(),
        now: DateTime(2026),
      ).goodToKnow)
        note.body,
    ];
    expect(notesFor(event), contains('Heavy rain'));
    expect(
      notesFor(event.copyWith(status: EventLifecycleStatus.active)),
      isNot(contains('Heavy rain')),
    );
  });
}
