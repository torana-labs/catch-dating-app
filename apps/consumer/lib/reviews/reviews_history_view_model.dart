import 'package:catch_consumer_app/reviews/reviews_history_state.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';

ReviewsHistoryState buildReviewsHistoryState({
  required AppLocalizations l10n,
  required String? uid,
  required CatchAsyncState<UserProfile?> user,
  CatchAsyncState<List<Review>>? reviews,
  CatchAsyncState<Map<String, GuestEventCard>>? events,
}) {
  if (uid == null) {
    return ReviewsHistoryEmpty(
      title: l10n.reviewsReviewsHistoryViewModelTitleSignInToSee,
      message: l10n.reviewsReviewsHistoryViewModelMessageYourPastEventReviews,
      signedOut: true,
    );
  }

  if (user.hasError) {
    return ReviewsHistoryError(
      title: l10n.reviewsReviewsHistoryViewModelTitleReviewsUnavailable,
      message: l10n.reviewsReviewsHistoryViewModelMessageCouldNotLoadYour,
      retryTarget: ReviewsHistoryRetryTarget.profile,
    );
  }

  final profile = user.value;
  if (profile == null || reviews == null) {
    return const ReviewsHistoryLoading();
  }

  if (reviews.hasError) {
    return ReviewsHistoryError(
      title: l10n.reviewsReviewsHistoryViewModelTitleReviewsUnavailable,
      message: l10n.reviewsReviewsHistoryViewModelMessageCouldNotLoadYourb38403,
      retryTarget: ReviewsHistoryRetryTarget.reviews,
    );
  }
  if (reviews.isLoading) return const ReviewsHistoryLoading();

  final reviewValues = reviews.value ?? const <Review>[];
  if (reviewValues.isEmpty) {
    return ReviewsHistoryEmpty(
      title: l10n.reviewsReviewsHistoryViewModelTitleNoReviewsYet,
      message: l10n.reviewsReviewsHistoryViewModelMessageAfterYouReviewA,
    );
  }

  final eventsById = events?.value ?? const <String, GuestEventCard>{};
  final rows = [
    for (final review in reviewValues)
      _row(
        l10n,
        review,
        review.eventId == null ? null : eventsById[review.eventId],
      ),
  ];

  return ReviewsHistoryContent(user: profile, rows: rows);
}

ReviewsHistoryRow _row(
  AppLocalizations l10n,
  Review review,
  GuestEventCard? event,
) {
  return ReviewsHistoryRow(
    review: review,
    contextLabel: reviewHistoryContextLabel(
      l10n: l10n,
      review: review,
      event: event,
    ),
    editEventId: review.eventId,
    eventTitle: event?.title,
  );
}
