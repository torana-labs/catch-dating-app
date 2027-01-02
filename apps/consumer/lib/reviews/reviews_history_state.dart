import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;

sealed class ReviewsHistoryState {
  const ReviewsHistoryState();

  static List<String> eventIdsFor(Iterable<Review> reviews) {
    final eventIds = <String>{
      for (final review in reviews)
        if (review.eventId != null) review.eventId!,
    };
    return List.unmodifiable(eventIds.toList()..sort());
  }
}

final class ReviewsHistoryLoading extends ReviewsHistoryState {
  const ReviewsHistoryLoading();
}

final class ReviewsHistoryEmpty extends ReviewsHistoryState {
  const ReviewsHistoryEmpty({
    required this.title,
    required this.message,
    this.signedOut = false,
  });

  final String title;
  final String message;

  /// Nobody is signed in, so signing in is the way on.
  final bool signedOut;
}

enum ReviewsHistoryRetryTarget { profile, reviews }

final class ReviewsHistoryError extends ReviewsHistoryState {
  const ReviewsHistoryError({
    required this.title,
    required this.message,
    required this.retryTarget,
  });

  final String title;
  final String message;
  final ReviewsHistoryRetryTarget retryTarget;
}

final class ReviewsHistoryContent extends ReviewsHistoryState {
  const ReviewsHistoryContent({required this.user, required this.rows});

  final UserProfile user;
  final List<ReviewsHistoryRow> rows;
}

final class ReviewsHistoryRow {
  const ReviewsHistoryRow({
    required this.review,
    required this.contextLabel,
    required this.editEventId,
    this.eventTitle,
  });

  final Review review;
  final String contextLabel;
  final String? editEventId;

  /// The reviewed night's name, when its card loaded.
  final String? eventTitle;

  bool get canEdit => editEventId != null;

  /// What the page draws in grey while the reviews load.
  static final sample = [
    for (var index = 0; index < 4; index++)
      ReviewsHistoryRow(
        review: Review(
          id: 'sample-$index',
          organizerId: '',
          reviewerName: CatchSkeleton.samplePersonName,
          rating: 5,
          comment: CatchSkeleton.sampleDescriptionText,
          createdAt: DateTime(2020),
        ),
        contextLabel: CatchSkeleton.sampleTimestampText,
        editEventId: null,
        eventTitle: CatchSkeleton.sampleRecordTitle,
      ),
  ];
}

String reviewHistoryContextLabel({
  required AppLocalizations l10n,
  required Review review,
  GuestEventCard? event,
}) {
  if (event != null) {
    return '${event.longDateLabel} · ${event.timeRangeLabel}';
  }
  if (review.eventId != null) return l10n.reviewsHistoryContextEvent;
  return l10n.reviewsHistoryContextOrganizer;
}
