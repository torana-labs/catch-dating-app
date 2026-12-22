import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_reviews/domain/review.dart';

/// A page record for [organizer] with [events] and [reviews] on it, for tests
/// and catalogs that already have those. The real one is built on the server;
/// `test/organizers/organizer_page_test.dart` reads the contract's own.
OrganizerPage buildOrganizerPage(
  Organizer organizer, {
  List<Event> events = const [],
  List<Review> reviews = const [],
  ActivityKind? mainActivity,
  bool verified = false,
  OrganizerPageClaim claim = OrganizerPageClaim.claimed,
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
    logoUrl: organizer.logoPhotoUrl,
    photos: [
      for (final photo in organizer.organizerPhotos)
        OrganizerPagePhoto(url: photo.url, thumbnailUrl: photo.thumbnailUrl),
    ],
    formats: organizer.tags,
    upcomingEvents: [for (final event in events) pageEventOf(event)],
    reviewSummary: OrganizerPageReviewSummary(
      rating: rated?.average,
      verifiedCount: rated?.count ?? 0,
      count: reviews.length,
      byStars: {
        for (var stars = 5; stars >= 1; stars--)
          stars: reviews.where((review) => review.rating == stars).length,
      },
    ),
    latestReviews: [
      for (final review in reviews)
        OrganizerPageReview(
          id: review.id,
          reviewerName: review.reviewerName,
          rating: review.rating,
          comment: review.comment,
          createdAt: review.createdAt,
          reply: switch (review.ownerResponse) {
            final reply? => OrganizerPageReviewReply(
              hostName: reply.hostName,
              hostAvatarUrl: reply.hostAvatarUrl,
              message: reply.message,
              updatedAt: reply.updatedAt,
            ),
            null => null,
          },
        ),
    ],
    followerCount: organizer.memberCount,
  );
}

/// [event] as a page record lists it.
PageEvent pageEventOf(Event event) => PageEvent(
  eventId: event.id,
  path: '/events/${event.id}/',
  title: event.title,
  activityKind: event.activityKind,
  startTime: event.startTime,
  endTime: event.endTime,
  timezone: event.eventTimezone,
  place: event.effectiveMeetingLocation?.name ?? '',
  priceLabel: event.priceInPaise == 0
      ? 'Free'
      : EventFormatters.priceInPaise(
          event.priceInPaise,
          currencyCode: event.currency,
        ),
  spotsLeft: event.spotsRemaining,
);
