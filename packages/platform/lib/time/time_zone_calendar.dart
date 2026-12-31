import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

bool _initialized = false;

void _ensureTimeZones() {
  if (_initialized) return;
  timezone_data.initializeTimeZones();
  _initialized = true;
}

bool isIanaTimeZone(String identifier) {
  _ensureTimeZones();
  try {
    timezone.getLocation(identifier.trim());
    return true;
  } on timezone.LocationNotFoundException {
    return false;
  }
}

DateTime timeZoneCalendarDateInstant(DateTime date, String identifier) {
  _ensureTimeZones();
  final location = timezone.getLocation(identifier.trim());
  return timezone.TZDateTime(location, date.year, date.month, date.day);
}

DateTime timeZoneCalendarDateAtInstant(DateTime instant, String identifier) {
  _ensureTimeZones();
  final location = timezone.getLocation(identifier.trim());
  return timezone.TZDateTime.from(instant, location);
}

/// Every time zone people live in, by its IANA name, in the order of the
/// places' names. Bare offsets and old names such as "US/Pacific" are left
/// out: each repeats a place.
List<String> timeZoneIdentifiers() {
  _ensureTimeZones();
  return timezone.timeZoneDatabase.locations.keys
      .where((zone) => _zoneRegions.contains(zone.split('/').first))
      .toList()
    ..sort((a, b) => timeZonePlaceName(a).compareTo(timeZonePlaceName(b)));
}

const _zoneRegions = {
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

/// The place a zone is named after: "Argentina/Buenos_Aires" is Buenos Aires.
String timeZonePlaceName(String identifier) =>
    identifier.split('/').last.replaceAll('_', ' ');

/// How far a zone is from UTC on [date], such as "UTC+05:30".
String timeZoneOffsetLabel(String identifier, DateTime date) {
  _ensureTimeZones();
  final minutes = timezone.TZDateTime(
    timezone.getLocation(identifier),
    date.year,
    date.month,
    date.day,
  ).timeZoneOffset.inMinutes;
  final hours = (minutes.abs() ~/ 60).toString().padLeft(2, '0');
  final rest = (minutes.abs() % 60).toString().padLeft(2, '0');
  return 'UTC${minutes < 0 ? '-' : '+'}$hours:$rest';
}
