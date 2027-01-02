import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart';
import 'package:catch_consumer_app/reviews/reviews_history_state.dart';
import 'package:catch_consumer_app/reviews/reviews_history_view_model.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_pages/reviews/write_review_sheet.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
        signedOut: true,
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
          onSignIn: () => context.go(
            signInLocation(from: Routes.reviewsHistoryScreen.path),
          ),
          onOpenPlans: () =>
              unawaited(context.pushNamed(Routes.calendarScreen.name)),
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
    required this.onSignIn,
    required this.onOpenPlans,
  });

  final ReviewsHistoryState state;
  final VoidCallback onRetryProfile;
  final VoidCallback? onRetryReviews;
  final ValueChanged<ReviewsHistoryRow>? onEditReview;
  final VoidCallback onSignIn;
  final VoidCallback onOpenPlans;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (state) {
      ReviewsHistoryLoading() => const CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [ReviewsHistorySkeleton()],
      ),
      ReviewsHistoryEmpty(:final title, :final message, :final signedOut) =>
        CatchEmptyState(
          icon: CatchIcons.feedback,
          title: title,
          message: message,
          actions: [
            CatchButton(
              label: signedOut ? l10n.sharedActionSignIn : l10n.youPlansTitle,
              onPressed: signedOut ? onSignIn : onOpenPlans,
            ),
          ],
        ),
      ReviewsHistoryError(:final title, :final message, :final retryTarget) =>
        CatchErrorState(
          retryLabel: l10n.sharedActionTryAgain,
          title: title,
          message: message,
          onRetry: switch (retryTarget) {
            ReviewsHistoryRetryTarget.profile => onRetryProfile,
            ReviewsHistoryRetryTarget.reviews => onRetryReviews,
          },
        ),
      ReviewsHistoryContent(:final rows) => CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [ReviewsHistoryList(rows: rows, onEditReview: onEditReview)],
      ),
    };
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
      onTap: edit,
      end: edit == null ? const CatchRowEnd.none() : const CatchRowEnd.opens(),
    );
  }
}

class ReviewsHistorySkeleton extends StatelessWidget {
  const ReviewsHistorySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return CatchSkeleton.content(
      child: CatchSection(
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
      onTap: null,
      end: const CatchRowEnd.none(),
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
