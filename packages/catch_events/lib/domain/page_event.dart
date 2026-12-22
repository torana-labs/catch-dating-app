import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:meta/meta.dart';

/// One event as a public page record lists it (`pageEvent` in
/// `contracts/shared/public_page_common.schema.json`): the server's own
/// words for its price and place, and the places left when the page was built.
///
/// The website draws the same rows from the same record, so nothing here is
/// worked out again. A guest's own lists use `GuestEventCard`, which carries no
/// live counts; booking reads the event itself.
@immutable
class PageEvent {
  const PageEvent({
    required this.eventId,
    required this.path,
    required this.title,
    required this.activityKind,
    required this.startTime,
    required this.endTime,
    required this.timezone,
    required this.place,
    required this.priceLabel,
    this.spotsLeft,
    this.soldBy,
  });

  /// Reads one entry of a page record's `upcomingEvents` or `pastMoments`.
  factory PageEvent.fromPage(Map<String, dynamic> data) {
    final event = Map<String, dynamic>.from(data['event'] as Map);
    final booking = Map<String, dynamic>.from(data['booking'] as Map);
    final end = event['endTime'] as String?;
    final location = event['meetingLocation'];
    return PageEvent(
      eventId: data['eventId'] as String,
      path: data['path'] as String,
      title: event['title'] as String,
      activityKind:
          ActivityKind.values.asNameMap()[event['activityKind']] ??
          ActivityKind.openActivity,
      startTime: DateTime.parse(event['startTime'] as String),
      endTime: end == null ? null : DateTime.parse(end),
      timezone: event['timezone'] as String?,
      place: switch (location) {
        {'name': final String name} when name.trim().isNotEmpty => name,
        _ => event['location'] as String? ?? '',
      },
      priceLabel: event['priceLabel'] as String,
      spotsLeft: booking['spotsLeft'] as int?,
      soldBy: data['source'] == 'external'
          ? PageEventSeller(
              url: Uri.parse(booking['url'] as String),
              label: booking['label'] as String,
            )
          : null,
    );
  }

  final String eventId;

  /// The event's page on the website.
  final String path;
  final String title;
  final ActivityKind activityKind;
  final DateTime startTime;
  final DateTime? endTime;
  final String? timezone;
  final String place;

  /// "₹499", "From ₹499", "Free", or that the price is not out yet.
  final String priceLabel;

  /// Places left on an event booked here; null for one sold elsewhere.
  final int? spotsLeft;

  /// Where an imported event is sold; null for one booked here.
  final PageEventSeller? soldBy;

  bool get isFull => spotsLeft == 0;

  /// The start on the event's own clock, wherever the reader is.
  DateTime get localStartTime {
    final zone = timezone;
    return zone != null && isIanaTimeZone(zone)
        ? timeZoneCalendarDateAtInstant(startTime, zone)
        : startTime.toLocal();
  }

  /// Still worth showing: a page built this morning may list an event that
  /// has ended since.
  bool isComingUpAt(DateTime now) => !(endTime ?? startTime).isBefore(now);

  @override
  bool operator ==(Object other) =>
      other is PageEvent &&
      other.eventId == eventId &&
      other.path == path &&
      other.title == title &&
      other.activityKind == activityKind &&
      other.startTime == startTime &&
      other.endTime == endTime &&
      other.timezone == timezone &&
      other.place == place &&
      other.priceLabel == priceLabel &&
      other.spotsLeft == spotsLeft &&
      other.soldBy == soldBy;

  @override
  int get hashCode => Object.hash(
    eventId,
    path,
    title,
    activityKind,
    startTime,
    endTime,
    timezone,
    place,
    priceLabel,
    spotsLeft,
    soldBy,
  );
}

/// The site an imported event is sold on, and its page there.
@immutable
class PageEventSeller {
  const PageEventSeller({required this.url, required this.label});

  final Uri url;

  /// "Luma", as the website names it.
  final String label;

  @override
  bool operator ==(Object other) =>
      other is PageEventSeller && other.url == url && other.label == label;

  @override
  int get hashCode => Object.hash(url, label);
}
