import 'package:catch_platform/time/time_zone_calendar.dart';

bool isProgramTimeZone(String identifier) => isIanaTimeZone(identifier);

/// Resolves a date-picker calendar value to midnight in the program's IANA
/// timezone. The device timezone never participates in the resulting instant.
DateTime programCalendarDateInstant(DateTime date, String identifier) {
  return timeZoneCalendarDateInstant(date, identifier);
}

/// Projects a stored instant back into the Program's civil calendar. Date
/// labels must use this value instead of the device timezone.
DateTime programCalendarDateAtInstant(DateTime instant, String identifier) {
  return timeZoneCalendarDateAtInstant(instant, identifier);
}

/// The last minute of [date] in the program's timezone: when a program whose
/// last day is [date] ends. Its first minute would leave a one-day program
/// ending as it starts, which the server refuses.
DateTime programLastDayEnd(DateTime date, String identifier) =>
    programCalendarDateInstant(
      DateTime(date.year, date.month, date.day + 1),
      identifier,
    ).subtract(const Duration(minutes: 1));
