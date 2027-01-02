import 'package:catch_events/events.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:meta/meta.dart';

/// How a guest gets a place, when booking alone is not enough.
enum EventPageJoining { approval, invitation, membership }

/// What the host does so nobody stands alone, as they switched it on.
enum EventPageWelcome { introductions, sharedActivities }

/// One event's public page, as the server builds it for the website and the
/// apps alike (`eventPublicPage/{eventId}`,
/// `contracts/firestore/event_public_pages.schema.json`). A draft's page
/// comes from the same builder, through the team's preview.
///
/// It says what the event is. What depends on the reader, such as booking,
/// their own place and whom they may message, comes from the event itself.
@immutable
class EventPage {
  const EventPage({
    required this.eventId,
    required this.path,
    required this.title,
    required this.activityKind,
    required this.startTime,
    required this.endTime,
    required this.timezone,
    required this.summary,
    required this.place,
    required this.priceLabel,
    required this.organizer,
    this.photoUrl,
    this.womenLed = false,
    this.isPaid = false,
    this.plan = const [],
    this.included,
    this.requirements,
    this.accessibility,
    this.cancellationPolicy = EventCancellationPolicyId.notApplicable,
    this.joining = const [],
    this.welcome = const [],
    this.bookedCount = 0,
    this.spotsLeft,
    this.showsWhoIsGoing = true,
    this.cancelled = false,
    this.reviews = const [],
    this.moreEvents = const [],
    this.soldBy,
  });

  factory EventPage.fromPage(Map<String, dynamic> data) {
    final item = _map(data['item']);
    final event = _map(item['event']);
    final capacity = _map(data['capacity']);
    final end = event['endTime'] as String?;
    final timezone = event['timezone'] as String?;
    return EventPage(
      eventId: data['eventId'] as String,
      path: data['path'] as String,
      title: event['title'] as String,
      activityKind:
          ActivityKind.values.asNameMap()[event['activityKind']] ??
          ActivityKind.openActivity,
      startTime: DateTime.parse(event['startTime'] as String),
      endTime: end == null ? null : DateTime.parse(end),
      timezone: timezone,
      summary: _text(event['summary']) ?? '',
      place: EventPageVenue.fromEvent(event),
      priceLabel: event['priceLabel'] as String,
      womenLed: item['womenLed'] == true,
      isPaid:
          (event['amountPaise'] as int? ?? 0) > 0 &&
          event['priceHidden'] != true,
      photoUrl: _text(event['photoUrl']),
      plan: [
        for (final step in _maps(event['itinerary']))
          EventPageStep(
            offsetMinutes: step['offsetMinutes'] as int,
            title: step['title'] as String,
            description: _text(step['description']),
            routeDistanceMeters: step['routeDistanceMeters'] as int?,
          ),
      ],
      included: _text(event['included']),
      requirements: _text(event['requirements']),
      accessibility: _text(event['accessibility']),
      cancellationPolicy:
          EventCancellationPolicyId.values
              .asNameMap()[event['cancellationPolicy']] ??
          EventCancellationPolicyId.notApplicable,
      joining: [
        if (event['admissionLabels'] case final List<Object?> labels)
          for (final label in labels)
            ?EventPageJoining.values.asNameMap()[label],
      ],
      welcome: [
        if (event['catchExperienceActivities'] case final List<Object?> items)
          for (final item in items) ?EventPageWelcome.values.asNameMap()[item],
      ],
      bookedCount: capacity['bookedCount'] as int? ?? 0,
      // Tickets sold elsewhere are not counted here, so the record's number
      // would be the whole capacity.
      spotsLeft: event['externalBooking'] == null
          ? capacity['spotsLeft'] as int?
          : null,
      showsWhoIsGoing: event['showGuestList'] != false,
      cancelled: data['cancelled'] == true,
      organizer: EventPageOrganizerCard.fromPage(_map(data['organizer'])),
      reviews: [
        for (final review in _maps(data['reviews']))
          PageReview.fromPage(review),
      ],
      moreEvents: [
        for (final event in _maps(data['moreEvents']))
          PageEvent.fromCard(event, timezone: timezone),
      ],
      soldBy: PageEventSeller.fromBooking(_map(item['booking'])),
    );
  }

  final String eventId;

  /// The page's own address on the website.
  final String path;
  final String title;
  final ActivityKind activityKind;
  final DateTime startTime;
  final DateTime? endTime;
  final String? timezone;
  final String summary;
  final EventPageVenue place;

  /// "₹499", "From ₹499", "Free", or that the price is not out yet.
  final String priceLabel;

  /// Run by women, as the host or the organizer declared it.
  final bool womenLed;

  /// Whether [priceLabel] is an amount a guest pays.
  final bool isPaid;
  final String? photoUrl;

  /// The running order, in time order; empty when the host wrote none.
  final List<EventPageStep> plan;
  final String? included;

  /// Empty when the host offers neither, and the page then says nothing.
  final List<EventPageWelcome> welcome;

  /// The host's own words, after any age limit.
  final String? requirements;
  final String? accessibility;
  final EventCancellationPolicyId cancellationPolicy;
  final List<EventPageJoining> joining;
  final int bookedCount;

  /// Null for an event sold elsewhere.
  final int? spotsLeft;

  /// False when the host keeps the guest list to themselves.
  final bool showsWhoIsGoing;
  final bool cancelled;
  final EventPageOrganizerCard organizer;

  /// The organizer's latest, whichever event each one is about.
  final List<PageReview> reviews;
  final List<PageEvent> moreEvents;

  /// Where an imported event is sold; null for one booked here.
  final PageEventSeller? soldBy;

  /// The start on the event's own clock, wherever the reader is.
  DateTime get localStartTime => pageClockTime(startTime, timezone);

  DateTime? get localEndTime => switch (endTime) {
    final end? => pageClockTime(end, timezone),
    null => null,
  };

  bool get isFull => spotsLeft == 0;
}

/// Where an event meets.
@immutable
class EventPageVenue {
  const EventPageVenue({
    required this.name,
    this.address,
    this.notes,
    this.coordinate,
  });

  factory EventPageVenue.fromEvent(Map<String, dynamic> event) {
    final meeting = event['meetingLocation'];
    final details = _text(event['locationDetails']);
    if (meeting is! Map) {
      return EventPageVenue(name: event['location'] as String, notes: details);
    }
    return EventPageVenue(
      name: _text(meeting['name']) ?? event['location'] as String,
      address: _text(meeting['address']),
      notes: _text(meeting['notes']) ?? details,
      coordinate: LocationCoordinate.fromNullable(
        latitude: (meeting['latitude'] as num?)?.toDouble(),
        longitude: (meeting['longitude'] as num?)?.toDouble(),
      ),
    );
  }

  final String name;
  final String? address;
  final String? notes;

  /// Null when the event names a place without a point on the map.
  final LocationCoordinate? coordinate;
}

/// One step of the running order.
@immutable
class EventPageStep {
  const EventPageStep({
    required this.offsetMinutes,
    required this.title,
    this.description,
    this.routeDistanceMeters,
  });

  /// Minutes after the event starts.
  final int offsetMinutes;
  final String title;
  final String? description;
  final int? routeDistanceMeters;
}

/// The organizer as their event pages introduce them.
@immutable
class EventPageOrganizerCard {
  const EventPageOrganizerCard({
    required this.organizerId,
    required this.name,
    required this.path,
    required this.city,
    this.logoUrl,
    this.verified = false,
    this.followerCount = 0,
    this.rating,
    this.reviewCount = 0,
  });

  factory EventPageOrganizerCard.fromPage(Map<String, dynamic> data) =>
      EventPageOrganizerCard(
        organizerId: data['organizerId'] as String,
        name: data['name'] as String,
        path: data['path'] as String,
        city: data['city'] as String,
        logoUrl: _map(data['logo'])['imageUrl'] as String?,
        verified: data['verified'] as bool,
        followerCount: data['followerCount'] as int,
        rating: (data['rating'] as num?)?.toDouble(),
        reviewCount: data['reviewCount'] as int,
      );

  final String organizerId;
  final String name;

  /// Their page's address on the website.
  final String path;
  final String city;
  final String? logoUrl;
  final bool verified;
  final int followerCount;
  final double? rating;
  final int reviewCount;
}

String? _text(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => null,
};

Map<String, dynamic> _map(Object? value) =>
    Map<String, dynamic>.from(value as Map);

List<Map<String, dynamic>> _maps(Object? value) => [
  if (value is List)
    for (final item in value) _map(item),
];
