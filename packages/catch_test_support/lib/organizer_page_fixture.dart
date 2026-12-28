import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:catch_reviews/domain/review.dart';

/// A page record for [organizer] with [events] and [reviews] on it, for tests
/// and catalogs that already have those. The real one is built on the server;
/// `packages/catch_organizers/test/domain/organizer_page_test.dart` reads the contract's own.
OrganizerPage buildOrganizerPage(
  Organizer organizer, {
  List<Event> events = const [],
  List<Review> reviews = const [],
  ActivityKind? mainActivity,
  bool verified = false,
  OrganizerPageClaim claim = OrganizerPageClaim.claimed,
  String? category,
  String? headline,
  List<OrganizerPageFact> facts = const [],
  List<OrganizerPageLink> links = const [],
  List<OrganizerNote> notes = const [],
  List<Event> pastEvents = const [],
  bool womenLed = false,
}) {
  final rated = organizer.verifiedRating;
  return OrganizerPage(
    organizerId: organizer.id,
    path: '/organizers/${organizer.id}/',
    name: organizer.name,
    description: organizer.description,
    city: cityLabel(organizer.location),
    area: organizer.area.isEmpty ? null : organizer.area,
    instagramHandle: organizer.instagramHandle?.replaceFirst('@', ''),
    mainActivity: mainActivity ?? events.firstOrNull?.activityKind,
    verified: verified,
    claim: claim,
    claimable: claim == OrganizerPageClaim.unclaimed,
    womenLed: womenLed,
    category: category,
    headline: headline,
    facts: facts,
    links: links,
    notes: notes,
    logoUrl: organizer.logoPhotoUrl,
    photos: [
      for (final photo in organizer.organizerPhotos)
        OrganizerPagePhoto(url: photo.url, thumbnailUrl: photo.thumbnailUrl),
    ],
    formats: organizer.tags,
    upcomingEvents: [for (final event in events) pageEventOf(event)],
    pastEvents: [for (final event in pastEvents) pageEventOf(event)],
    reviewSummary: OrganizerPageReviewSummary(
      rating: rated?.average,
      verifiedCount: rated?.count ?? 0,
      count: reviews.length,
    ),
    latestReviews: [for (final review in reviews) pageReviewOf(review)],
    followerCount: organizer.memberCount,
  );
}

/// [review] as a page record shows it.
PageReview pageReviewOf(Review review) => PageReview(
  id: review.id,
  reviewerName: review.reviewerName,
  rating: review.rating,
  comment: review.comment,
  createdAt: review.createdAt,
  verified: review.verificationStatus == 'verified',
  reply: switch (review.ownerResponse) {
    final reply? => PageReviewReply(
      hostName: reply.hostName,
      hostAvatarUrl: reply.hostAvatarUrl,
      message: reply.message,
      updatedAt: reply.updatedAt,
    ),
    null => null,
  },
);

/// [event] as a page record lists it.
PageEvent pageEventOf(Event event, {bool womenLed = false}) => PageEvent(
  eventId: event.id,
  path: '/events/${event.id}/',
  title: event.title,
  activityKind: event.activityKind,
  startTime: event.startTime,
  endTime: event.endTime,
  timezone: event.eventTimezone,
  place: event.effectiveMeetingLocation?.name ?? '',
  priceLabel: event.priceHiddenForGuests
      ? 'Price when booking opens'
      : event.priceInPaise == 0
      ? 'Free'
      : EventFormatters.priceInPaise(
          event.priceInPaise,
          currencyCode: event.currency,
        ),
  photoUrl: event.photoUrl,
  spotsLeft: event.spotsRemaining,
  cameCount: event.checkedInCount,
  womenLed: womenLed,
);
