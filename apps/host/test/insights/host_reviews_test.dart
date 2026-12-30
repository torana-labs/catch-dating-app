import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/insights/host_reviews_body.dart';
import 'package:catch_host_app/insights/host_reviews_controller.dart';
import 'package:catch_host_app/insights/host_reviews_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Review _review(
  String id, {
  String? eventId = 'supper',
  bool answered = false,
}) => Review(
  id: id,
  organizerId: 'club-1',
  eventId: eventId,
  reviewerName: 'Guest $id',
  rating: 4,
  comment: 'Comment $id',
  createdAt: DateTime(2026, 12, 20),
  ownerResponse: answered
      ? ReviewOwnerResponse(
          hostUserId: 'host-1',
          hostName: 'Meher',
          message: 'Thank you.',
          createdAt: DateTime(2026, 12, 21),
          updatedAt: DateTime(2026, 12, 21),
        )
      : null,
);

Future<void> _pump(
  WidgetTester tester,
  HostReviewsState state, {
  HostReviewsFilter filter = HostReviewsFilter.toAnswer,
  ValueChanged<HostReviewsFilter>? onFilter,
  ValueChanged<Review>? onReview,
  VoidCallback? onRetry,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: CatchRoot(
      child: CatchScreen(
        body: HostReviewsBody(
          state: state,
          filter: filter,
          onFilter: onFilter ?? (_) {},
          onReview: onReview,
          onRetry: onRetry ?? () {},
        ),
      ),
    ),
  ),
);

final _content = HostReviewsState(
  status: HostReviewsStatus.content,
  events: [
    HostReviewsEvent(
      eventId: 'supper',
      title: 'Long Table Supper',
      date: DateTime(2026, 12, 19),
      reviews: [_review('a'), _review('b', answered: true)],
    ),
    HostReviewsEvent(reviews: [_review('c', eventId: null, answered: true)]),
  ],
);

void main() {
  test('reviews sit under their events, the newest event first', () async {
    final container = ProviderContainer.test(
      overrides: [
        watchReviewsForOrganizerProvider('club-1').overrideWith(
          (ref) => Stream.value([
            _review('a'),
            _review('c', eventId: null),
            _review('b'),
          ]),
        ),
        watchEventProvider('supper').overrideWith(
          (ref) => Stream.value(
            buildEvent(id: 'supper').copyWith(name: 'Long Table Supper'),
          ),
        ),
      ],
    );
    final provider = hostReviewsControllerProvider('club-1');
    container.listen(provider, (_, _) {});
    expect(container.read(provider).status, HostReviewsStatus.loading);
    await container.read(watchReviewsForOrganizerProvider('club-1').future);
    // Reading the reviews starts reading their events.
    container.read(provider);
    await container.read(watchEventProvider('supper').future);
    final state = container.read(provider);
    expect(state.events.map((event) => event.title), [
      'Long Table Supper',
      null,
    ]);
    expect(state.events.first.reviews.map((review) => review.id), ['a', 'b']);
    expect(state.toAnswer, 3);
    expect(state.capped, isFalse);
  });

  testWidgets('To answer leaves out answered reviews; All shows the replies', (
    tester,
  ) async {
    final opened = <String>[];
    final filters = <HostReviewsFilter>[];
    await _pump(
      tester,
      _content,
      onReview: (review) => opened.add(review.id),
      onFilter: filters.add,
    );
    expect(find.text('To answer (1)'), findsOneWidget);
    expect(find.text('Long Table Supper'), findsOneWidget);
    expect(find.text('Guest b'), findsNothing);
    expect(find.text('On your page'), findsNothing);
    await tester.tap(find.text('Guest a'));
    expect(opened, ['a']);
    await tester.tap(find.text('All'));
    expect(filters, [HostReviewsFilter.all]);

    await _pump(
      tester,
      _content,
      filter: HostReviewsFilter.all,
      onReview: (_) {},
    );
    expect(find.textContaining('Your reply: Thank you.'), findsNWidgets(2));
    expect(find.text('On your page'), findsOneWidget);
  });

  testWidgets('a host who may not edit the page only reads', (tester) async {
    await _pump(tester, _content);
    expect(
      find.text('Only people who can edit your page can reply.'),
      findsOneWidget,
    );
    expect(find.byIcon(CatchIcons.disclosure), findsNothing);
  });

  testWidgets('nothing left to answer, no reviews, and a failed read', (
    tester,
  ) async {
    await _pump(
      tester,
      HostReviewsState(
        status: HostReviewsStatus.content,
        events: [
          HostReviewsEvent(reviews: [_review('b', answered: true)]),
        ],
      ),
    );
    expect(find.text('All answered'), findsOneWidget);
    expect(find.text('To answer (0)'), findsOneWidget);

    await _pump(
      tester,
      const HostReviewsState(status: HostReviewsStatus.content),
    );
    expect(find.text('No reviews yet'), findsOneWidget);

    var retries = 0;
    await _pump(
      tester,
      const HostReviewsState(status: HostReviewsStatus.error),
      onRetry: () => retries++,
    );
    expect(find.text('We couldn’t load reviews'), findsOneWidget);
    expect(find.text('No reviews yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);

    await _pump(
      tester,
      const HostReviewsState(status: HostReviewsStatus.loading),
    );
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('No reviews yet'), findsNothing);
  });
}
