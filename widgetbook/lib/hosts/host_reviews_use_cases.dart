import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/insights/host_reviews_body.dart';
import 'package:catch_host_app/insights/host_reviews_state.dart';
import 'package:catch_pages/reviews/host_event_review_row.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[P1 product surfaces]/Host operations/Reviews';

Review _review(String id, String name, int rating, String comment) => Review(
  id: id,
  organizerId: 'organizer-1',
  eventId: 'supper',
  reviewerName: name,
  rating: rating,
  comment: comment,
  createdAt: DateTime(2030, 12, 20),
);

final _supper = _review(
  'supper-1',
  'Aanya Mehta',
  5,
  'Best table of the year. I left with four new numbers.',
);

HostReviewsState _state(List<Review> reviews) => HostReviewsState(
  status: HostReviewsStatus.content,
  events: [
    if (reviews.isNotEmpty)
      HostReviewsEvent(
        eventId: 'supper',
        title: 'Long Table Supper',
        date: DateTime(2030, 12, 19),
        reviews: reviews,
      ),
  ],
);

Widget _body(HostReviewsState state, {bool canReply = true}) => CatchRoot(
  child: CatchScreen(
    body: HostReviewsBody(
      state: state,
      filter: HostReviewsFilter.toAnswer,
      onFilter: (_) {},
      onReview: canReply ? (_) {} : null,
      onRetry: () {},
    ),
  ),
);

@widgetbook.UseCase(name: 'To answer', type: HostReviewsBody, path: _path)
Widget hostReviewsToAnswer(BuildContext context) => _body(_state([_supper]));

@widgetbook.UseCase(name: 'Read only', type: HostReviewsBody, path: _path)
Widget hostReviewsReadOnly(BuildContext context) =>
    _body(_state([_supper]), canReply: false);

@widgetbook.UseCase(name: 'No reviews yet', type: HostReviewsBody, path: _path)
Widget hostReviewsEmpty(BuildContext context) => _body(_state([]));

@widgetbook.UseCase(name: 'New reply', type: ReviewReplyScreen, path: _path)
Widget reviewReplyNew(BuildContext context) => ProviderScope(
  overrides: [
    watchReviewProvider(_supper.id).overrideWithValue(AsyncData(_supper)),
    watchEventProvider('supper').overrideWithValue(const AsyncData(null)),
  ],
  child: ReviewReplyScreen(reviewId: _supper.id),
);

@widgetbook.UseCase(
  name: 'Booked and anonymous',
  type: HostEventReviewRow,
  path: _path,
)
Widget hostEventReviewRows(BuildContext context) => CatchPageBody.screen(
  child: CatchSection(
    children: [
      HostEventReviewRow(
        name: _supper.reviewerName,
        rating: _supper.rating,
        comment: _supper.comment,
        bookedOnCatch: true,
        onTap: () {},
      ),
      const HostEventReviewRow(
        name: 'Rohan Iyer',
        rating: 3,
        comment: 'Good food, a little loud.',
        anonymous: true,
      ),
    ],
  ),
);
