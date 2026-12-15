import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/bookings.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/contexts/reviews/data/reviews_repository.dart';
import 'package:catch_dating_app/pages/reviews/review_keys.dart';
import 'package:catch_dating_app/pages/reviews/write_review_sheet.dart';
import 'package:catch_dating_app/reviews/presentation/reviews_history_state.dart';
import 'package:catch_dating_app/reviews/presentation/reviews_history_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The reviews a guest has written, newest first, each one editable while its
/// night is known.
class ReviewsHistoryScreen extends ConsumerWidget {
  const ReviewsHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uidAsync = ref.watch(uidProvider);
    final uidState = catchAsyncStateFromAsyncValue(uidAsync);
    final uid = uidState.value;
    final userAsync = uid == null
        ? const AsyncData<UserProfile?>(null)
        : ref.watch(watchUserProfileProvider);
    final reviewsAsync = uid == null
        ? null
        : ref.watch(watchReviewsByUserProvider(uid));
    final reviewsState = reviewsAsync == null
        ? null
        : catchAsyncStateFromAsyncValue(reviewsAsync);
    final reviews = reviewsState?.value;
    // Reviewed events come from the guest's own event cards, never a join.
    final AsyncValue<Map<String, GuestEventCard>> eventsAsync =
        uid != null &&
            reviews != null &&
            ReviewsHistoryState.eventIdsFor(reviews).isNotEmpty
        ? ref.watch(
            watchOwnEventCardsForEventsProvider(
              OwnEventCardsQuery(
                uid: uid,
                eventIds: ReviewsHistoryState.eventIdsFor(reviews),
              ),
            ),
          )
        : const AsyncData<Map<String, GuestEventCard>>({});

    final l10n = context.l10n;
    final state = uidAsync.when<ReviewsHistoryState>(
      loading: () => const ReviewsHistoryLoading(),
      error: (_, _) => ReviewsHistoryEmpty(
        title: l10n.reviewsReviewsHistoryScreenTitleSignInToSee,
        message: l10n.reviewsReviewsHistoryScreenMessageYourPastEventReviews,
      ),
      data: (uid) => buildReviewsHistoryState(
        l10n: l10n,
        uid: uid,
        user: catchAsyncStateFromAsyncValue(userAsync),
        reviews: reviewsState,
        events: catchAsyncStateFromAsyncValue(eventsAsync),
      ),
    );

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('reviews-history-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.reviewsReviewsHistoryScreenTitleReviewHistory,
          back: CatchTopBarBack(label: l10n.reviewsHistoryBack),
        ),
        body: ReviewsHistoryBody(
          state: state,
          onRetryProfile: () => ref.invalidate(watchUserProfileProvider),
          onRetryReviews: uid == null
              ? null
              : () => ref.invalidate(watchReviewsByUserProvider(uid)),
          onEditReview: state is ReviewsHistoryContent
              ? (row) => _showEditReviewSheet(context, state, row)
              : null,
        ),
      ),
    );
  }
}

class ReviewsHistoryBody extends StatelessWidget {
  const ReviewsHistoryBody({
    super.key,
    required this.state,
    required this.onRetryProfile,
    required this.onRetryReviews,
    required this.onEditReview,
  });

  final ReviewsHistoryState state;
  final VoidCallback onRetryProfile;
  final VoidCallback? onRetryReviews;
  final ValueChanged<ReviewsHistoryRow>? onEditReview;

  @override
  Widget build(BuildContext context) {
    final child = switch (state) {
      ReviewsHistoryLoading() => const ReviewsHistorySkeleton(),
      ReviewsHistoryEmpty(:final title, :final message) => CatchEmptyState(
        icon: CatchIcons.feedback,
        title: title,
        message: message,
      ),
      ReviewsHistoryError(:final title, :final message, :final retryTarget) =>
        CatchErrorState(
          retryLabel: context.l10n.sharedActionTryAgain,
          title: title,
          message: message,
          onRetry: switch (retryTarget) {
            ReviewsHistoryRetryTarget.profile => onRetryProfile,
            ReviewsHistoryRetryTarget.reviews => onRetryReviews,
          },
        ),
      ReviewsHistoryContent(:final rows) => ReviewsHistoryList(
        rows: rows,
        onEditReview: onEditReview,
      ),
    };
    return CatchPageBody.screen(
      variant: CatchPageBodyVariant.fixed,
      children: [child],
    );
  }
}

class ReviewsHistoryList extends StatelessWidget {
  const ReviewsHistoryList({
    super.key,
    required this.rows,
    required this.onEditReview,
  });

  final List<ReviewsHistoryRow> rows;
  final ValueChanged<ReviewsHistoryRow>? onEditReview;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: context.l10n.reviewsHistoryWrittenTitle,
      children: [
        for (final row in rows)
          ReviewHistoryRow(row: row, onEditReview: onEditReview),
      ],
    );
  }
}

/// One review: the night, when it was, the stars given, the words and any
/// reply from the host.
class ReviewHistoryRow extends StatelessWidget {
  const ReviewHistoryRow({
    super.key,
    required this.row,
    required this.onEditReview,
  });

  final ReviewsHistoryRow row;
  final ValueChanged<ReviewsHistoryRow>? onEditReview;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final review = row.review;
    final edit = row.canEdit && onEditReview != null
        ? () => onEditReview!(row)
        : null;
    final title = row.eventTitle;
    final comment = review.comment.trim();
    final response = review.ownerResponse;
    return CatchIndexRow(
      key: ReviewKeys.editReviewButton(review.id),
      title: title ?? row.contextLabel,
      subtitle: title == null ? null : row.contextLabel,
      meta: l10n.reviewsHistoryRating(rating: review.rating),
      body: comment.isEmpty ? null : comment,
      footer: response == null
          ? null
          : CatchText(
              l10n.reviewsHistoryHostReplied(
                hostName: response.hostName,
                message: response.message,
              ),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
      density: CatchIndexRowSize.regular,
      action: edit == null
          ? null
          : CatchIndexRowAction(
              label: l10n.reviewsHistoryEdit,
              onPressed: edit,
            ),
      onTap: edit,
    );
  }
}

class ReviewsHistorySkeleton extends StatelessWidget {
  const ReviewsHistorySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return CatchSkeleton.content(
      child: CatchSection(
        title: context.l10n.reviewsHistoryWrittenTitle,
        children: [
          for (var index = 0; index < 4; index++)
            const ReviewHistoryRowSkeleton(),
        ],
      ),
    );
  }
}

class ReviewHistoryRowSkeleton extends StatelessWidget {
  const ReviewHistoryRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchIndexRow(
      title: l10n.reviewsReviewsSectionTextReviews,
      subtitle: l10n.reviewsReviewsSectionMessageEditReview,
      meta: l10n.reviewsHistoryRating(rating: 5),
      body: l10n.reviewsReviewsHistoryScreenMessageYourPastEventReviews,
      density: CatchIndexRowSize.regular,
      onTap: null,
    );
  }
}

Future<void> _showEditReviewSheet(
  BuildContext context,
  ReviewsHistoryContent state,
  ReviewsHistoryRow row,
) {
  final eventId = row.editEventId;
  if (eventId == null) return Future<void>.value();
  return showWriteReviewSheet(
    context: context,
    organizerId: row.review.organizerId,
    eventId: eventId,
    reviewer: state.user,
    existingReview: row.review,
  );
}
