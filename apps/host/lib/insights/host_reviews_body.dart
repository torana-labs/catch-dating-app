import 'package:catch_host_app/insights/host_reviews_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The organizer's reviews: the ones to answer or all of them, under the
/// event each is about. Someone who may not edit the page reads them.
class HostReviewsBody extends StatelessWidget {
  const HostReviewsBody({
    super.key,
    required this.state,
    required this.filter,
    required this.onFilter,
    required this.onReview,
    required this.onRetry,
  });

  final HostReviewsState state;
  final HostReviewsFilter filter;
  final ValueChanged<HostReviewsFilter> onFilter;

  /// Opens the reply to a review; null when this person may not reply.
  final ValueChanged<Review>? onReview;
  final VoidCallback onRetry;

  static final _sample = HostReviewsState(
    status: HostReviewsStatus.content,
    events: [
      HostReviewsEvent(
        eventId: 'sample',
        title: CatchSkeleton.sampleRecordTitle,
        date: DateTime(2026),
        reviews: [
          for (var review = 0; review < 4; review += 1)
            Review(
              id: 'sample-$review',
              organizerId: '',
              reviewerName: CatchSkeleton.samplePersonName,
              rating: 5,
              comment:
                  '${CatchSkeleton.sampleDescriptionText} '
                  '${CatchSkeleton.sampleSupportingText}',
              createdAt: DateTime(2026),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostReviewsStatus.loading:
        return CatchSkeleton.content(
          child: HostReviewsBody(
            state: _sample,
            filter: filter,
            onFilter: (_) {},
            onReview: null,
            onRetry: onRetry,
          ),
        );
      case HostReviewsStatus.error:
        return CatchErrorState(
          title: l10n.hostReviewsErrorTitle,
          message: l10n.hostReviewsErrorBody,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: onRetry,
        );
      case HostReviewsStatus.content:
        break;
    }
    if (state.events.isEmpty) {
      return CatchEmptyState(
        icon: CatchIcons.rating,
        title: l10n.hostReviewsEmptyTitle,
        message: l10n.hostReviewsEmptyBody,
      );
    }
    final events = state.of(filter);
    return CatchPageBody.screen(
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          CatchPageTabBar<HostReviewsFilter>.segmented(
            key: const ValueKey<String>('host-reviews-view'),
            selected: filter,
            label: l10n.hostReviewsTitle,
            onChanged: onFilter,
            options: [
              CatchOption(
                value: HostReviewsFilter.toAnswer,
                label: l10n.hostReviewsToAnswer(count: state.toAnswer),
              ),
              CatchOption(
                value: HostReviewsFilter.all,
                label: l10n.hostReviewsAll,
              ),
            ],
          ),
          if (events.isEmpty)
            CatchEmptyState(
              title: l10n.hostReviewsAnsweredTitle,
              message: l10n.hostReviewsAnsweredBody,
            )
          else
            CatchText(
              onReview == null
                  ? l10n.hostReviewsReplyLocked
                  : l10n.hostReviewsReplyNote,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
          for (final event in events)
            CatchSection(
              title: event.eventId == null
                  ? l10n.hostReviewsNoEvent
                  : event.title,
              kicker: switch (event.date) {
                null => null,
                final date => DateFormat.yMMMd(
                  Localizations.localeOf(context).toLanguageTag(),
                ).format(date),
              },
              children: [
                for (final review in event.reviews)
                  HostEventReviewRow(
                    key: ValueKey<String>('host-review-${review.id}'),
                    name: review.reviewerName,
                    rating: review.rating,
                    comment: switch (review.ownerResponse) {
                      null => review.comment,
                      final reply => l10n.hostEventReviewsWithReply(
                        comment: review.comment,
                        reply: reply.message,
                      ),
                    },
                    anonymous: review.isAnonymous,
                    bookedOnCatch: review.source == 'catchEvent',
                    onTap: switch (onReview) {
                      null => null,
                      final open => () => open(review),
                    },
                  ),
              ],
            ),
          if (state.capped && filter == HostReviewsFilter.all)
            CatchText(
              l10n.hostReviewsLatest(count: state.count),
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
        ],
      ),
    );
  }
}
