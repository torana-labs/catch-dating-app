import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/pages/event/event_detail_information_state.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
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
    final rows = eventDetailInformationStateFrom(
      event: event,
      l10n: AppLocalizationsEn(),
    ).goodToKnowRows;
    expect(rows.any((row) => row.body == 'Heavy rain'), isTrue);
    expect(
      eventDetailInformationStateFrom(
        event: event.copyWith(status: EventLifecycleStatus.active),
        l10n: AppLocalizationsEn(),
      ).goodToKnowRows.any((row) => row.body == 'Heavy rain'),
      isFalse,
    );
  });
}
