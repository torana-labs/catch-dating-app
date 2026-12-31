import 'package:catch_reviews/domain/review.dart';
import 'package:flutter/foundation.dart';

/// Where the organizer's reviews are: reading, read, or unable to read.
enum HostReviewsStatus { loading, content, error }

/// Which reviews the Reviews screen lists.
enum HostReviewsFilter { toAnswer, all }

/// The reviews of one event, newest first.
@immutable
class HostReviewsEvent {
  const HostReviewsEvent({
    required this.reviews,
    this.eventId,
    this.title,
    this.date,
  });

  /// Null for reviews left on the page without naming an event.
  final String? eventId;

  /// Null until the event is read, or when it can't be.
  final String? title;
  final DateTime? date;
  final List<Review> reviews;
}

/// Everything the Reviews screen shows, as plain values.
@immutable
class HostReviewsState {
  const HostReviewsState({
    required this.status,
    this.events = const <HostReviewsEvent>[],
    this.capped = false,
  });

  final HostReviewsStatus status;

  /// The event with the newest review first.
  final List<HostReviewsEvent> events;

  /// Older reviews exist than the ones read.
  final bool capped;

  int get count => events.fold(0, (sum, event) => sum + event.reviews.length);

  int get toAnswer => of(
    HostReviewsFilter.toAnswer,
  ).fold(0, (sum, event) => sum + event.reviews.length);

  /// The events [filter] lists; one left without a review is not listed.
  List<HostReviewsEvent> of(HostReviewsFilter filter) => switch (filter) {
    HostReviewsFilter.all => events,
    HostReviewsFilter.toAnswer => [
      for (final event in events)
        if ([
              for (final review in event.reviews)
                if (review.ownerResponse == null) review,
            ]
            case final waiting when waiting.isNotEmpty)
          HostReviewsEvent(
            eventId: event.eventId,
            title: event.title,
            date: event.date,
            reviews: waiting,
          ),
    ],
  };
}

/// [reviews] by event, keeping the order they were read in.
Map<String?, List<Review>> hostReviewsByEvent(List<Review> reviews) {
  final byEvent = <String?, List<Review>>{};
  for (final review in reviews) {
    (byEvent[review.eventId] ??= []).add(review);
  }
  return byEvent;
}
