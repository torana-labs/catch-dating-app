import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/route_event_plan.dart';
import 'package:catch_dating_app/contexts/reviews/domain/review.dart';
import 'package:catch_dating_app/pages/event/event_page_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime(2026, 6, 1, 9);
  final start = DateTime(2026, 6, 6, 7);

  EventPageState stateFor({
    int? bookedCount,
    List<Review>? reviews,
    List<Event> moreEvents = const [],
    bool canWriteReview = false,
    String? currentUid,
  }) => eventPageStateFrom(
    event: buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
      bookedCount: bookedCount,
    ),
    organizer: buildOrganizer(),
    reviews: reviews ?? const [],
    moreEvents: moreEvents,
    l10n: l10n,
    now: now,
    canWriteReview: canWriteReview,
    currentUid: currentUid,
  );

  test('leaves out the sections the event has nothing for', () {
    final state = stateFor();

    expect(state.plan, isNull);
    expect(state.going, isNull);
    expect(state.reviews, isNull);
    expect(state.more, isNull);
    expect(state.yourPlace.isEmpty, isTrue);
    expect(state.organizer.name, 'Stride Social');
    expect(state.host.name, 'Stride Social');
  });

  test('shows the drawn route and its length under the place', () {
    final plan = RouteEventPlan.socialRun.copyWith(
      path: const [
        RoutePoint(latitude: 19.0, longitude: 72.8),
        RoutePoint(latitude: 19.01, longitude: 72.8),
        RoutePoint(latitude: 19.02, longitude: 72.8),
      ],
    );
    final state = eventPageStateFrom(
      event: buildEvent(
        startTime: start,
        endTime: start.add(const Duration(hours: 1)),
        eventFormat: EventFormatSnapshot.fromActivityKind(
          ActivityKind.socialRun,
          activityDetails: {'routePlan': plan.toJson()},
        ),
      ),
      organizer: buildOrganizer(),
      reviews: const [],
      moreEvents: const [],
      l10n: l10n,
      now: now,
    );

    expect(state.place.routePath, hasLength(3));
    expect(state.place.routeDistance, 'About 2.2 km route');
  });

  test('has no route line when no path is drawn', () {
    final place = stateFor().place;

    expect(place.routePath, isEmpty);
    expect(place.routeDistance, isNull);
  });

  test('counts who is going without naming anyone', () {
    final going = stateFor(bookedCount: 3).going!;

    expect(going.title, '3 going · 17 places left');
    expect(going.note, l10n.eventPageGoingNote);
  });

  test('offers a review to write, or the guest\'s own to edit', () {
    final none = stateFor(canWriteReview: true).reviews!;
    expect(none.items, isEmpty);
    expect(none.writeLabel, l10n.reviewsReviewsSectionLabelWriteAReview);

    final own = stateFor(
      canWriteReview: true,
      currentUid: 'runner-1',
      reviews: [
        buildReview(rating: 4),
        buildReview(id: 'r2'),
      ],
    ).reviews!;
    expect(own.writeLabel, l10n.reviewsReviewsSectionLabelEditYourReview);
    expect(own.note, l10n.eventPageReviewsNote(rating: '4.5', count: 2));
    expect(own.items.first.rating, '★ 4');
  });

  test('lists the organiser\'s next events, soonest first, at most six', () {
    Event other(String id, int days, {bool cancelled = false}) => buildEvent(
      id: id,
      startTime: now.add(Duration(days: days)),
      endTime: now.add(Duration(days: days, hours: 2)),
      status: cancelled
          ? EventLifecycleStatus.cancelled
          : EventLifecycleStatus.active,
    );
    final more = stateFor(
      moreEvents: [
        buildEvent(
          startTime: start,
          endTime: start.add(const Duration(hours: 2)),
        ),
        other('past', -3),
        other('cancelled', 2, cancelled: true),
        for (var day = 9; day >= 1; day -= 1) other('e$day', day),
      ],
    ).more!;

    expect(more.title, 'More from Stride Social');
    expect(more.events.map((item) => item.event.id), [
      'e1',
      'e2',
      'e3',
      'e4',
      'e5',
      'e6',
    ]);
  });
}
