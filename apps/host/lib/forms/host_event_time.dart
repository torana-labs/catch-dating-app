import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:catch_ui/catch_ui.dart';

/// [at] on the event's own clock, wherever this phone is.
DateTime _there(DateTime at, String? timezone) =>
    timezone != null && isIanaTimeZone(timezone)
    ? timeZoneCalendarDateAtInstant(at, timezone)
    : at.toLocal();

/// When something is on the event's own clock. The zone is named only when
/// this phone's clock differs.
String hostOfferTime(DateTime at, {required String? timezone}) {
  final there = _there(at, timezone);
  final time = AppTimeFormatters.dateTime(there);
  return there.timeZoneOffset == at.toLocal().timeZoneOffset
      ? time
      : '$time ${there.timeZoneName}';
}

/// An event's day for its tile in a list.
CatchIndexRowDate hostEventDate(DateTime at, String? timezone) {
  final there = _there(at, timezone);
  return CatchIndexRowDate(
    day: AppTimeFormatters.shortWeekday(there),
    date: '${there.day}',
  );
}
