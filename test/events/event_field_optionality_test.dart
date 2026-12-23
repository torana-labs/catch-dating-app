import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_page_state.dart';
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
    EventPageStatus? statusFor(Event event) => eventPageStatusFrom(
      event: event,
      participation: null,
      now: DateTime(2026),
      l10n: AppLocalizationsEn(),
    );
    expect(statusFor(event)?.kind, EventPageStatusKind.cancelled);
    expect(statusFor(event)?.body, 'Heavy rain');
    final active = event.copyWith(status: EventLifecycleStatus.active);
    expect(statusFor(active), isNull);
  });
}
