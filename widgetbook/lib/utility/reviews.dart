import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart'
    show watchOwnEventCardsForEventsProvider;
import 'package:catch_consumer_app/reviews/reviews_history_screen.dart';
import 'package:catch_consumer_app/reviews/reviews_history_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_pages/reviews/review_response_sheet.dart';
import 'package:catch_pages/reviews/write_review_sheet.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/design_fixtures/utility_surface_fixtures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';
import '../support/contract_preview.dart';
import '../support/page_preview.dart';
import '../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';

final _reviews = UtilitySurfaceFixtures.reviews;

@widgetbook.UseCase(
  name: 'Screen states',
  type: ReviewsHistoryScreen,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewsHistoryScreenStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'ReviewsHistoryScreen',
    contractId: 'screen.reviews.history',
    children: [
      WidgetbookPageStateCard(
        label: 'signed out',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            uidStream: Stream<String?>.value(null),
            profileStream: Stream.value(null),
            reviewsStream: Stream.value(_reviews),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'profile loading',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            profileStream: widgetbookUtilityLoadingStream<UserProfile?>(),
            reviewsStream: Stream.value(_reviews),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'profile error',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            profileStream: widgetbookUtilityErrorStream('Profile failed'),
            reviewsStream: Stream.value(_reviews),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'reviews loading',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            reviewsStream: widgetbookUtilityLoadingStream<List<Review>>(),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'reviews error',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            reviewsStream: widgetbookUtilityErrorStream('Reviews failed'),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty reviews',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            reviewsStream: Stream.value(const <Review>[]),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'review list with event context',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            reviewsStream: Stream.value(_reviews),
            eventsStream: Stream.value([widgetbookUtilityEvent]),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'event context missing',
        child: WidgetbookUtilityDeviceFrame(
          child: _ReviewsScope(
            reviewsStream: Stream.value(_reviews.take(1).toList()),
            eventsStream: Stream.value(const <Event>[]),
            child: const ReviewsHistoryScreen(),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'History body states',
  type: ReviewsHistoryBody,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewsHistoryBodyStates(BuildContext context) {
  final rows = _reviewHistoryRows();
  return WidgetbookPageCatalogFrame(
    title: 'ReviewsHistoryBody',
    contractId: 'screen.reviews.history.body',
    children: [
      WidgetbookPageStateCard(
        label: 'content',
        child: SizedBox(
          height: WidgetbookPreviewLayout.feedbackViewportHeight,
          child: ReviewsHistoryBody(
            state: ReviewsHistoryContent(
              user: widgetbookUtilityViewer,
              rows: rows,
            ),
            onRetryProfile: widgetbookNoop,
            onRetryReviews: widgetbookNoop,
            onEditReview: _noopReviewHistoryEdit,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty',
        child: SizedBox(
          height: WidgetbookPreviewLayout.sliverPreviewHeight,
          child: ReviewsHistoryBody(
            state: const ReviewsHistoryEmpty(
              title: 'No reviews yet',
              message: 'Reviews you write after events will appear here.',
            ),
            onRetryProfile: widgetbookNoop,
            onRetryReviews: widgetbookNoop,
            onEditReview: _noopReviewHistoryEdit,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'error',
        child: SizedBox(
          height: WidgetbookPreviewLayout.sliverPreviewHeight,
          child: ReviewsHistoryBody(
            state: const ReviewsHistoryError(
              title: 'Reviews unavailable',
              message: 'Could not load your reviews.',
              retryTarget: ReviewsHistoryRetryTarget.reviews,
            ),
            onRetryProfile: widgetbookNoop,
            onRetryReviews: widgetbookNoop,
            onEditReview: _noopReviewHistoryEdit,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'History list states',
  type: ReviewsHistoryList,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewsHistoryListStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'ReviewsHistoryList',
    contractId: 'screen.reviews.history.list',
    children: [
      WidgetbookPageStateCard(
        label: 'rows',
        child: SizedBox(
          height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
          child: ReviewsHistoryList(
            rows: _reviewHistoryRows(),
            onEditReview: _noopReviewHistoryEdit,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'History skeleton states',
  type: ReviewsHistorySkeleton,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewsHistorySkeletonStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'ReviewsHistorySkeleton',
    contractId: 'screen.reviews.history.skeleton',
    children: [
      WidgetbookPageStateCard(
        label: 'loading list',
        child: SizedBox(
          height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
          child: ReviewsHistorySkeleton(),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'History row skeleton states',
  type: ReviewHistoryRowSkeleton,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewHistoryItemSkeletonStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'ReviewHistoryRowSkeleton',
    contractId: 'screen.reviews.history.row_skeleton',
    children: [
      WidgetbookPageStateCard(
        label: 'loading row',
        child: ReviewHistoryRowSkeleton(),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'History row states',
  type: ReviewHistoryRow,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewHistoryItemStates(BuildContext context) {
  final editableReview = _reviews.first;
  final responseReview = _reviewWithOwnerResponse();
  return WidgetbookPageCatalogFrame(
    title: 'ReviewHistoryRow',
    contractId: 'screen.reviews.history.row',
    children: [
      WidgetbookPageStateCard(
        label: 'editable own review',
        child: ReviewHistoryRow(
          row: ReviewsHistoryRow(
            review: editableReview,
            contextLabel: 'Sunday Sea Face Crew · Jun 22',
            editEventId: editableReview.eventId,
          ),
          onEditReview: _noopReviewHistoryEdit,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'host response',
        child: ReviewHistoryRow(
          row: ReviewsHistoryRow(
            review: responseReview,
            contextLabel: 'Bandra afterglow run · missing event context',
            editEventId: null,
          ),
          onEditReview: _noopReviewHistoryEdit,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Response sheet states',
  type: ReviewResponseSheet,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget reviewResponseSheetStates(BuildContext context) {
  final responseReview = _reviewWithOwnerResponse();
  return WidgetbookPageCatalogFrame(
    title: 'ReviewResponseSheet',
    contractId: 'component.reviews.response_sheet',
    children: [
      WidgetbookPageStateCard(
        label: 'new response',
        child: WidgetbookUtilitySheetFrame(
          child: IgnorePointer(
            child: ReviewResponseSheet(review: _reviews.first),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'edit response',
        child: WidgetbookUtilitySheetFrame(
          child: IgnorePointer(
            child: ReviewResponseSheet(review: responseReview),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Sheet states',
  type: WriteReviewSheet,
  path: '[P3 utility surfaces]/Reviews history',
)
Widget writeReviewSheetStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'WriteReviewSheet',
    contractId: 'screen.reviews.history.edit_sheet',
    children: [
      WidgetbookPageStateCard(
        label: 'write review',
        child: WidgetbookUtilitySheetFrame(
          child: IgnorePointer(
            child: WriteReviewSheet(
              organizerId: 'widgetbook-club',
              eventId: widgetbookUtilityEvent.id,
              reviewer: widgetbookUtilityViewer,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'edit review with delete action',
        child: WidgetbookUtilitySheetFrame(
          child: IgnorePointer(
            child: WriteReviewSheet(
              organizerId: 'widgetbook-club',
              eventId: widgetbookUtilityEvent.id,
              reviewer: widgetbookUtilityViewer,
              existingReview: _reviews.first,
            ),
          ),
        ),
      ),
    ],
  );
}

class _ReviewsScope extends StatelessWidget {
  const _ReviewsScope({
    required this.child,
    this.uidStream,
    this.profileStream,
    this.reviewsStream,
    this.eventsStream,
  });

  final Widget child;
  final Stream<String?>? uidStream;
  final Stream<UserProfile?>? profileStream;
  final Stream<List<Review>>? reviewsStream;
  final Stream<List<Event>>? eventsStream;

  @override
  Widget build(BuildContext context) {
    final eventIds = <String>{
      for (final review in _reviews)
        if (review.eventId != null) review.eventId!,
    };
    return WidgetbookFixtureScope(
      overrides: [
        uidProvider.overrideWith(
          (ref) =>
              uidStream ?? Stream<String?>.value(widgetbookUtilityViewerUid),
        ),
        watchUserProfileProvider.overrideWith(
          (ref) =>
              profileStream ??
              Stream<UserProfile?>.value(widgetbookUtilityViewer),
        ),
        watchReviewsByUserProvider(
          widgetbookUtilityViewerUid,
        ).overrideWith((ref) => reviewsStream ?? Stream.value(_reviews)),
        if (eventIds.isNotEmpty)
          watchOwnEventCardsForEventsProvider.overrideWith(
            (ref, query) =>
                (eventsStream ?? Stream.value([widgetbookUtilityEvent])).map(
                  (events) => {
                    for (final event in events)
                      event.id: GuestEventCard.fromEvent(event),
                  },
                ),
          ),
      ],
      child: child,
    );
  }
}

Review _reviewWithOwnerResponse() {
  final existing = _reviews.where((review) => review.ownerResponse != null);
  if (existing.isNotEmpty) return existing.first;
  return _reviews.first.copyWith(
    ownerResponse: ReviewOwnerResponse(
      hostUserId: 'host-mira',
      hostName: 'Mira Shah',
      message: 'Thanks for the thoughtful review. We will keep this route.',
      createdAt: widgetbookUtilityCalendarNow,
      updatedAt: widgetbookUtilityCalendarNow,
    ),
  );
}

List<ReviewsHistoryRow> _reviewHistoryRows() {
  final editableReview = _reviews.first;
  final responseReview = _reviewWithOwnerResponse();
  return [
    ReviewsHistoryRow(
      review: editableReview,
      contextLabel: 'Sunday Sea Face Crew · Jun 22',
      editEventId: editableReview.eventId,
    ),
    ReviewsHistoryRow(
      review: responseReview,
      contextLabel: 'Bandra afterglow run · missing event context',
      editEventId: null,
    ),
  ];
}

void _noopReviewHistoryEdit(ReviewsHistoryRow row) {}
