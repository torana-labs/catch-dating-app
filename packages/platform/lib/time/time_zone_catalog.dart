import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:timezone/timezone.dart' as tz;

/// Every time zone people live in, by its IANA name, in the order of the
/// places' names. Bare offsets and old names such as "US/Pacific" are left
/// out: each repeats a place.
List<String> timeZoneIdentifiers() {
  isIanaTimeZone('UTC'); // Initializes the shared database once.
  return tz.timeZoneDatabase.locations.keys
      .where((zone) => _regions.contains(zone.split('/').first))
      .toList()
    ..sort((a, b) => timeZonePlace(a).compareTo(timeZonePlace(b)));
}

const _regions = {
  'Africa',
  'America',
  'Antarctica',
  'Asia',
  'Atlantic',
  'Australia',
  'Europe',
  'Indian',
  'Pacific',
};

/// Geographic names come from IANA. User-facing explanatory copy is localized
/// by the caller; offsets reflect the selected program date, including DST.
String timeZoneUtcOffset(String identifier, DateTime date) {
  isIanaTimeZone('UTC');
  final location = tz.getLocation(identifier);
  final local = tz.TZDateTime(location, date.year, date.month, date.day);
  final minutes = local.timeZoneOffset.inMinutes;
  final absolute = minutes.abs();
  final hours = (absolute ~/ 60).toString().padLeft(2, '0');
  final remainder = (absolute % 60).toString().padLeft(2, '0');
  return 'UTC${minutes < 0 ? '-' : '+'}$hours:$remainder';
}

/// The place a zone is named after: "America/Argentina/Buenos_Aires" is Buenos
/// Aires.
String timeZonePlace(String identifier) =>
    identifier.split('/').last.replaceAll('_', ' ');
