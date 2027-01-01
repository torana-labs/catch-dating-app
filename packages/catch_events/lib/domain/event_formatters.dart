import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';

class EventFormatters {
  static String shortMonth(DateTime dateTime) =>
      AppTimeFormatters.shortMonth(dateTime);

  static String longMonth(DateTime dateTime) =>
      AppTimeFormatters.longMonth(dateTime);

  static String shortWeekday(DateTime dateTime) =>
      AppTimeFormatters.shortWeekday(dateTime);

  static String longWeekday(DateTime dateTime) =>
      AppTimeFormatters.longWeekday(dateTime);

  static String shortDate(DateTime dateTime) =>
      AppTimeFormatters.weekdayDayMonth(dateTime);

  static String longDate(DateTime dateTime) =>
      AppTimeFormatters.longDate(dateTime);

  static String time(DateTime dateTime) => AppTimeFormatters.time(dateTime);

  /// The clock times. An event that ends another day names it; one that only
  /// runs past midnight does not.
  static String timeRange(
    DateTime startTime,
    DateTime endTime, {
    String separator = ' – ',
  }) {
    final end = endsAnotherDay(startTime, endTime)
        ? '${shortDate(endTime)}, ${time(endTime)}'
        : time(endTime);
    return '${time(startTime)}$separator$end';
  }

  /// Whether the end needs its day: it falls at noon the next day or later.
  static bool endsAnotherDay(DateTime startTime, DateTime endTime) =>
      !endTime.isBefore(
        DateTime(startTime.year, startTime.month, startTime.day + 1, 12),
      );

  static String distanceKm(double distanceKm, {bool includeUnit = true}) {
    final value = distanceKm == distanceKm.roundToDouble()
        ? '${distanceKm.round()}'
        : distanceKm.toStringAsFixed(1);
    return includeUnit ? '${value}km' : value;
  }

  static String priceInPaise(
    int paise, {
    String currencyCode = defaultCurrencyCode,
  }) => formatMinorCurrency(paise, currencyCode: currencyCode);

  /// 45 minutes, 2 hours, 1 hour 30 minutes.
  static String durationMinutes(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return [
      if (hours > 0) hours == 1 ? '1 hour' : '$hours hours',
      if (rest > 0 || hours == 0) rest == 1 ? '1 minute' : '$rest minutes',
    ].join(' ');
  }
}

/// The date and time labels an event list shows, from a guest event card.
extension GuestEventCardFormattingX on GuestEventCard {
  DateTime localTime(DateTime instant) {
    final zone = eventTimezone;
    return zone != null && isIanaTimeZone(zone)
        ? timeZoneCalendarDateAtInstant(instant, zone)
        : instant;
  }

  DateTime get localStartTime => localTime(startTime);
  DateTime? get localEndTime => switch (endTime) {
    final end? => localTime(end),
    null => null,
  };

  String get longDateLabel => EventFormatters.longDate(localStartTime);
  String get timeRangeLabel => switch (localEndTime) {
    final end? => EventFormatters.timeRange(localStartTime, end),
    null => EventFormatters.time(localStartTime),
  };
}

extension EventFormattingX on Event {
  DateTime localTime(DateTime instant) {
    final zone = eventTimezone;
    return zone != null && isIanaTimeZone(zone)
        ? timeZoneCalendarDateAtInstant(instant, zone)
        : instant;
  }

  DateTime get localStartTime => localTime(startTime);
  DateTime get localEndTime => localTime(endTime);

  String get shortDateLabel => EventFormatters.shortDate(localStartTime);
  String get longDateLabel => EventFormatters.longDate(localStartTime);
  String get timeRangeLabel =>
      EventFormatters.timeRange(localStartTime, localEndTime);
  String get compactTimeRangeLabel =>
      EventFormatters.timeRange(localStartTime, localEndTime, separator: '–');

  String get activitySummaryLabel => eventFormat.isDistanceBased
      ? '${EventFormatters.distanceKm(distanceKm)} · ${pace.label}'
      : eventFormat.label;
}
