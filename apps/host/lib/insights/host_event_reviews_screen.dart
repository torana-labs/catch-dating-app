import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Every review of one event, newest first; tapping one opens the reply
/// screen, whose reply shows with the review on the organizer's page.
class HostEventReviewsScreen extends ConsumerWidget {
  const HostEventReviewsScreen({
    super.key,
    required this.eventId,
    this.eventTitle,
  });

  final String eventId;
  final String? eventTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-reviews-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          kicker: eventTitle,
          title: l10n.hostEventReportReviewsTitle,
        ),
        body: HostEventReviewsBody(
          reviews: ref.watch(watchReviewsForEventProvider(eventId)),
          onReview: (review) => unawaited(openReviewReply(context, review)),
          onRetry: () => ref.invalidate(watchReviewsForEventProvider(eventId)),
        ),
      ),
    );
  }
}

/// The reviews as rows, newest first, with a note on replying.
class HostEventReviewsBody extends StatelessWidget {
  const HostEventReviewsBody({
    super.key,
    required this.reviews,
    required this.onReview,
    required this.onRetry,
  });

  final AsyncValue<List<Review>> reviews;
  final ValueChanged<Review> onReview;
  final VoidCallback onRetry;

  /// Four reviews of two lines each.
  static final _sample = [
    for (var index = 0; index < 4; index += 1)
      Review(
        id: 'sample-$index',
        organizerId: '',
        reviewerName: CatchSkeleton.samplePersonName,
        rating: 5,
        comment:
            '${CatchSkeleton.sampleDescriptionText} '
            '${CatchSkeleton.sampleSupportingText}',
        createdAt: DateTime(2026),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchAsyncBody<List<Review>>(
      value: reviews,
      sample: _sample,
      lane: CatchPageBodySize.reading,
      failed: l10n.hostEventReviewsFailed,
      errorContext: AppErrorContext.event,
      onRetry: onRetry,
      emptyBuilder: (reviews) => reviews.isNotEmpty
          ? null
          : CatchEmptyState(
              icon: CatchIcons.rating,
              title: l10n.hostReviewsEmptyTitle,
              message: l10n.hostReviewsEmptyBody,
            ),
      sectionsBuilder: (reviews) => [
        CatchText(
          l10n.hostReviewsReplyNote,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
        ),
        CatchSection(
          children: [
            for (final review in [
              ...reviews,
            ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
              HostEventReviewRow(
                key: ValueKey<String>('host-event-review-${review.id}'),
                name: review.reviewerName,
                rating: review.rating,
                comment: review.comment,
                reply: review.ownerResponse?.message,
                anonymous: review.isAnonymous,
                bookedOnCatch: review.source == 'catchEvent',
                onTap: () => onReview(review),
              ),
          ],
        ),
      ],
    );
  }
}
