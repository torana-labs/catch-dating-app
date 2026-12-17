import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/route_event_plan.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/reviews/domain/review.dart';
import 'package:catch_dating_app/pages/event/event_detail_information_state.dart';
import 'package:catch_dating_app/pages/event/event_price_copy.dart';
import 'package:catch_dating_app/pages/event/event_route_labels.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';

/// The event page as one model, shared with the website's event page
/// (`website/src/features/events/eventPageModel.ts`): the same sections in
/// the same order, each null or empty when the event has nothing to show, so
/// the section disappears. The platform changes only the frame.
///
/// In order: the head (photo, kicker, title, host), three facts, what it is,
/// the plan, where, good to know, who's going, the organiser, what people
/// say and more from the organiser. The app adds the booked guest's own
/// rows ([yourPlace]) after the head, and in who's going it names only
/// people the guest knows.
@immutable
class EventPageState {
  const EventPageState({
    required this.eventId,
    required this.title,
    required this.kicker,
    required this.format,
    required this.photoUrl,
    required this.host,
    required this.when,
    required this.where,
    required this.price,
    required this.description,
    required this.plan,
    required this.place,
    required this.goodToKnow,
    required this.going,
    required this.organizer,
    required this.reviews,
    required this.more,
    this.yourPlace = const EventPageYourPlace(),
  });

  final String eventId;
  final String title;

  /// The activity and the day: "Trivia · Tue 3 Nov".
  final String kicker;
  final CatchFormat format;
  final String? photoUrl;
  final EventPageHost host;
  final EventPageFact when;
  final EventPageFact where;
  final EventPageFact price;
  final String? description;
  final EventPagePlan? plan;
  final EventPagePlace place;
  final List<EventPageNote> goodToKnow;
  final EventPageGoing? going;
  final EventPageOrganizer organizer;
  final EventPageReviews? reviews;
  final EventPageMore? more;
  final EventPageYourPlace yourPlace;
}

/// Who hosts it, under the title.
@immutable
class EventPageHost {
  const EventPageHost({
    required this.organizerId,
    required this.name,
    required this.verified,
    required this.rating,
  });

  final String organizerId;
  final String name;
  final bool verified;

  /// "4.8 from 212 reviews", or null before the first review.
  final String? rating;
}

/// One of the three facts under the title.
@immutable
class EventPageFact {
  const EventPageFact({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;
}

@immutable
class EventPagePlan {
  const EventPagePlan({required this.title, required this.steps});

  final String title;
  final List<EventPagePlanStep> steps;
}

@immutable
class EventPagePlanStep {
  const EventPagePlanStep({
    required this.time,
    required this.title,
    this.body,
    this.tag,
  });

  /// "7:30", the step's clock time.
  final String time;
  final String title;
  final String? body;

  /// "3 km" for a route leg.
  final String? tag;
}

/// Where: the meeting point, its note, and the map when there is a
/// coordinate.
@immutable
class EventPagePlace {
  const EventPagePlace({
    required this.name,
    required this.note,
    required this.coordinate,
    required this.mapLabel,
    this.routePath = const [],
    this.routeDistance,
  });

  final String name;
  final String? note;
  final LocationCoordinate? coordinate;
  final String mapLabel;

  /// The host's drawn route, start to finish; empty when there is none.
  final List<LocationCoordinate> routePath;

  /// The route's length line ("About 5.2 km route"), when one is drawn.
  final String? routeDistance;
}

/// The colour a Good to know tile's kicker takes: the board's colours for
/// what to expect, what to bring, attendance and cancelling.
enum EventPageNoteTone { info, danger, success, warning, secondary }

@immutable
class EventPageNote {
  const EventPageNote({
    required this.label,
    required this.body,
    required this.tone,
  });

  final String label;
  final String body;
  final EventPageNoteTone tone;
}

/// Who's going: a count and the places left. The page names nobody; the app
/// names only people the guest knows.
@immutable
class EventPageGoing {
  const EventPageGoing({required this.title, required this.note});

  final String title;
  final String note;
}

@immutable
class EventPageOrganizer {
  const EventPageOrganizer({
    required this.id,
    required this.name,
    required this.logoUrl,
    required this.meta,
  });

  final String id;
  final String name;
  final String? logoUrl;

  /// "Bandra West · 1,284 followers".
  final String? meta;
}

@immutable
class EventPageReviews {
  const EventPageReviews({
    required this.note,
    required this.items,
    required this.writeLabel,
  });

  final String? note;
  final List<EventPageReview> items;

  /// "Write a review" or "Edit your review" when the guest can write one.
  final String? writeLabel;
}

@immutable
class EventPageReview {
  const EventPageReview({
    required this.review,
    required this.name,
    required this.rating,
    required this.body,
    required this.meta,
    required this.badge,
    required this.verified,
  });

  final Review review;
  final String name;

  /// "★ 5": the stars as the row's value.
  final String rating;
  final String body;

  /// The month, and the organiser's reply when there is one.
  final String meta;
  final String badge;
  final bool verified;
}

@immutable
class EventPageMore {
  const EventPageMore({required this.title, required this.events});

  final String title;
  final List<EventPageMoreEvent> events;
}

@immutable
class EventPageMoreEvent {
  const EventPageMoreEvent({
    required this.event,
    required this.when,
    required this.title,
    required this.price,
    required this.format,
    required this.formatLabel,
    this.photoUrl,
  });

  final Event event;
  final String when;
  final String title;
  final String price;
  final CatchFormat format;
  final String formatLabel;
  final String? photoUrl;
}

/// The booked guest's own rows: the companion and bringing someone. Each is
/// off unless the guest has it.
@immutable
class EventPageYourPlace {
  const EventPageYourPlace({this.companion = false, this.invite = false});

  final bool companion;
  final bool invite;

  bool get isEmpty => !companion && !invite;
}

/// The page for [event], from the event, its organiser, the reviews the
/// guest can read and the organiser's other events.
EventPageState eventPageStateFrom({
  required Event event,
  required Organizer? organizer,
  required List<Review> reviews,
  required List<Event> moreEvents,
  required AppLocalizations l10n,
  required DateTime now,
  String? currentUid,
  bool canWriteReview = false,
  EventPageYourPlace yourPlace = const EventPageYourPlace(),
}) {
  final start = event.localStartTime;
  final day = _day(start);
  final organizerName =
      organizer?.name ?? event.organizerSummary?.name ?? event.title;
  final placeName = event.locationName.trim();
  final address = event.effectiveMeetingLocation?.address?.trim();
  final hasAddress =
      address != null && address.isNotEmpty && address != placeName;
  final placeNote = event.locationNotes?.trim();
  final routePlan = event.eventFormat.routePlan;
  final routePath = routePlan?.pathCoordinates ?? const <LocationCoordinate>[];
  final description = event.description.trim();
  final information = eventDetailInformationStateFrom(event: event, l10n: l10n);
  return EventPageState(
    eventId: event.id,
    title: event.title,
    kicker: l10n.eventPageKicker(activity: event.eventFormat.label, day: day),
    format: catchFormatForActivity(event.activityKind),
    photoUrl: event.photoUrl,
    host: EventPageHost(
      organizerId: event.organizerId,
      name: organizerName,
      verified: organizer?.organizerAuthority.isOwnerVerified ?? false,
      rating: organizer == null || organizer.reviewCount <= 0
          ? null
          : l10n.eventPageHostRating(
              rating: organizer.rating.toStringAsFixed(1),
              count: organizer.reviewCount,
            ),
    ),
    when: EventPageFact(
      label: l10n.eventPageFactWhen,
      value: day,
      note: l10n.eventPageTimeRange(
        start: EventFormatters.time(start),
        end: EventFormatters.time(event.localEndTime),
      ),
    ),
    where: EventPageFact(
      label: l10n.eventPageFactWhere,
      value: placeName,
      note: hasAddress ? address : null,
    ),
    price: EventPageFact(
      label: l10n.eventPageFactPrice,
      value: eventPriceLabel(l10n, event),
      note: event.priceInPaise > 0 && !event.priceHiddenForGuests
          ? l10n.eventPagePerPlace
          : null,
    ),
    description: description.isEmpty ? null : description,
    plan: _planFor(event, l10n),
    place: EventPagePlace(
      name: hasAddress ? '$placeName, $address' : placeName,
      note: placeNote == null || placeNote.isEmpty ? null : placeNote,
      coordinate: LocationCoordinate.fromNullable(
        latitude: event.effectiveStartingPointLat,
        longitude: event.effectiveStartingPointLng,
      ),
      mapLabel: l10n.eventPageMapLabel(place: placeName),
      routePath: routePath,
      routeDistance: routePath.length < 2
          ? null
          : l10n.eventPageRouteDistance(
              distance: routeDistanceKmLabel(routePlan!.pathDistanceMeters),
            ),
    ),
    goodToKnow: [
      for (final row in information.goodToKnowRows)
        EventPageNote(
          label: row.title,
          body: row.body,
          tone: switch (row.kind) {
            EventDetailFactKind.requirements => EventPageNoteTone.danger,
            EventDetailFactKind.experience => EventPageNoteTone.info,
            EventDetailFactKind.attendance => EventPageNoteTone.success,
            EventDetailFactKind.cancellation => EventPageNoteTone.warning,
            _ => EventPageNoteTone.secondary,
          },
        ),
      for (final row in information.signUpRows)
        EventPageNote(
          label: row.title,
          body: row.body,
          tone: EventPageNoteTone.secondary,
        ),
    ],
    going: _goingFor(event, l10n),
    organizer: EventPageOrganizer(
      id: event.organizerId,
      name: organizerName,
      logoUrl: organizer?.logoPhotoUrl,
      meta: organizer == null ? null : _organizerMeta(organizer, l10n),
    ),
    reviews: _reviewsFor(
      reviews,
      l10n,
      currentUid: currentUid,
      canWrite: canWriteReview,
    ),
    more: _moreFor(event, moreEvents, organizerName, l10n, now),
    yourPlace: yourPlace,
  );
}

/// "Tue 3 Nov".
String _day(DateTime time) =>
    EventFormatters.shortDate(time).replaceAll(',', '');

EventPagePlan? _planFor(Event event, AppLocalizations l10n) {
  if (!event.planVisibleToGuests || event.itinerary.isEmpty) return null;
  final start = event.localStartTime;
  final part = start.hour < 12
      ? 'morning'
      : start.hour < 17
      ? 'afternoon'
      : 'evening';
  return EventPagePlan(
    title: l10n.eventPagePlanTitle(part: part),
    steps: [
      for (final step in event.itinerary)
        EventPagePlanStep(
          time: _clock(start.add(Duration(minutes: step.offsetMinutes))),
          title: step.title,
          body: switch (step.description?.trim()) {
            final text? when text.isNotEmpty => text,
            _ => null,
          },
          tag: switch (step.routeDistanceMeters) {
            final metres? when metres > 0 => l10n.eventPageDistance(
              kilometres: EventFormatters.distanceKm(
                metres / 1000,
                includeUnit: false,
              ),
            ),
            _ => null,
          },
        ),
    ],
  );
}

/// "7:30": the plan's clock, without the period.
String _clock(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '$hour:${time.minute.toString().padLeft(2, '0')}';
}

EventPageGoing? _goingFor(Event event, AppLocalizations l10n) {
  // The host can hide who else is going, and nobody booked is nothing to
  // show: the dock still counts the places.
  if (!event.showGuestList || event.signedUpCount <= 0) return null;
  final going = event.signedUpCount;
  return EventPageGoing(
    title: event.isFull
        ? l10n.eventPageGoingFull(going: going)
        : l10n.eventPageGoingTitle(going: going, left: event.spotsRemaining),
    note: l10n.eventPageGoingNote,
  );
}

String? _organizerMeta(Organizer organizer, AppLocalizations l10n) {
  final parts = <String>[
    if (organizer.area.trim().isNotEmpty) organizer.area.trim(),
    if (organizer.memberCount > 0)
      l10n.eventPageOrganizerFollowers(count: organizer.memberCount),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

EventPageReviews? _reviewsFor(
  List<Review> reviews,
  AppLocalizations l10n, {
  required String? currentUid,
  required bool canWrite,
}) {
  final wroteOne =
      currentUid != null &&
      reviews.any((review) => review.reviewerUserId == currentUid);
  final writeLabel = !canWrite
      ? null
      : wroteOne
      ? l10n.reviewsReviewsSectionLabelEditYourReview
      : l10n.reviewsReviewsSectionLabelWriteAReview;
  if (reviews.isEmpty && writeLabel == null) return null;
  final total = reviews.fold<int>(0, (sum, review) => sum + review.rating);
  return EventPageReviews(
    note: reviews.isEmpty
        ? null
        : l10n.eventPageReviewsNote(
            rating: (total / reviews.length).toStringAsFixed(1),
            count: reviews.length,
          ),
    writeLabel: writeLabel,
    items: [
      for (final review in reviews)
        EventPageReview(
          review: review,
          name: review.reviewerName,
          rating: l10n.eventPageReviewStars(rating: review.rating),
          body: review.comment,
          meta: switch (review.ownerResponse) {
            final reply? => l10n.eventPageReviewReply(
              month: _month(review.createdAt),
              host: reply.hostName,
              reply: reply.message,
            ),
            null => _month(review.createdAt),
          },
          verified: review.verificationStatus == 'verified',
          badge: review.verificationStatus == 'verified'
              ? l10n.eventPageReviewVerified(brand: Brand.name)
              : l10n.eventPageReviewUnverified,
        ),
    ],
  );
}

/// "Oct 2026".
String _month(DateTime time) =>
    '${EventFormatters.shortMonth(time)} ${time.year}';

EventPageMore? _moreFor(
  Event event,
  List<Event> others,
  String organizerName,
  AppLocalizations l10n,
  DateTime now,
) {
  final coming =
      others
          .where(
            (other) =>
                other.id != event.id &&
                !other.isCancelled &&
                other.endTime.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
  if (coming.isEmpty) return null;
  return EventPageMore(
    title: l10n.eventPageMoreTitle(organizer: organizerName),
    events: [
      for (final other in coming.take(6))
        EventPageMoreEvent(
          event: other,
          when:
              '${_day(other.localStartTime)} · '
              '${EventFormatters.time(other.localStartTime)}',
          title: other.title,
          price: eventPriceLabel(l10n, other),
          format: catchFormatForActivity(other.activityKind),
          formatLabel: other.eventFormat.label,
          photoUrl: other.photoUrl,
        ),
    ],
  );
}
