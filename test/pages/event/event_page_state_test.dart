import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime(2026, 6, 1, 9);
  final start = DateTime(2026, 6, 6, 7);

  EventPageState stateOf(Event event, {EventPage? page}) => eventPageStateFrom(
    page: page ?? buildEventPage(event, organizer: buildOrganizer()),
    event: event,
    l10n: l10n,
    now: now,
  );

  EventPageState stateFor({
    int? bookedCount,
    List<Review> published = const [],
    List<Review> actionable = const [],
    List<Event> moreEvents = const [],
    bool canWriteReview = false,
    String? currentUid,
  }) {
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
      bookedCount: bookedCount,
    );
    return eventPageStateFrom(
      page: buildEventPage(
        event,
        organizer: buildOrganizer(),
        reviews: published,
        moreEvents: moreEvents,
      ),
      event: event,
      reviews: actionable,
      l10n: l10n,
      now: now,
      canWriteReview: canWriteReview,
      currentUid: currentUid,
    );
  }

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

  test('shows the plan whoever is looking', () {
    // The page used to hide a running order the website shows.
    final event = buildEvent(
      startTime: start,
      itinerary: const [
        EventItineraryItem(
          id: 'gather',
          kind: EventItineraryKind.gather,
          offsetMinutes: 0,
          title: 'Gather at the gate',
        ),
        EventItineraryItem(
          id: 'run',
          kind: EventItineraryKind.activity,
          offsetMinutes: 15,
          title: 'Social 5K',
          routeDistanceMeters: 5000,
        ),
      ],
    ).copyWith(planVisibleToGuests: false);

    final plan = stateOf(event).plan!;
    expect(plan.title, 'The plan for the morning');
    expect(plan.steps.map((step) => step.time), ['7:00', '7:15']);
    expect(plan.steps.last.tag, isNotNull);
  });

  test('says what to know in the website order', () {
    final event = buildEvent(
      startTime: start,
      priceInPaise: 49900,
      eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.dinner),
      eventPolicy: EventPolicyBundle(
        admissionPolicy: const EventAdmissionPolicy.manualApproval(
          capacityLimit: 12,
        ),
        pricingPolicy: const EventPricingPolicy.fixed(
          MoneyAmount.inPaise(49900),
        ),
        cancellationPolicy: const EventCancellationPolicy.flexible(),
      ),
    );
    final notes = stateOf(
      event,
      page: buildEventPage(
        event,
        included: 'Three courses.',
        requirements: 'Ages 21 and over.',
        accessibility: 'Step-free entrance.',
      ),
    ).goodToKnow;

    expect(notes.take(5).map((note) => note.label), [
      l10n.eventPageIncluded,
      l10n.eventPageBring,
      l10n.eventPageAccessibility,
      l10n.eventPageCancellation,
      l10n.eventPageJoining,
    ]);
    expect(notes[3].body, contains('Full refund up to 6 hours'));
    expect(notes[4].body, l10n.eventPageJoiningApproval);
  });

  test('a cancelled event says so and drops what no longer applies', () {
    final event = buildEvent(
      startTime: start,
      priceInPaise: 49900,
      bookedCount: 3,
      status: EventLifecycleStatus.cancelled,
    );
    final state = stateOf(event);

    expect(state.goodToKnow, hasLength(1));
    expect(state.goodToKnow.single.body, l10n.eventPageCancelledNote);
    expect(state.going, isNull);
  });

  test('a price the host still hides has no per-place note', () {
    final event = buildEvent(
      startTime: start,
      priceInPaise: 49900,
    ).copyWith(priceHiddenUntilBookingOpens: true);
    final state = stateOf(event);

    expect(state.price.value, 'Price when booking opens');
    expect(state.price.note, isNull);
  });

  test('an end on another day is dated', () {
    String? range(DateTime end) =>
        stateOf(buildEvent(startTime: start, endTime: end)).when.note;

    expect(range(start.add(const Duration(hours: 2))), isNot(contains('Jun')));
    expect(range(start.add(const Duration(hours: 20))), contains('Sun 7 Jun'));
  });

  test('a draft draws from its record alone', () {
    final state = eventPageStateFrom(
      page: buildEventPage(buildEvent(startTime: start)),
      event: null,
      l10n: l10n,
      now: now,
    );
    expect(state.place.routePath, isEmpty);
    expect(state.goodToKnow, isEmpty);
  });

  test('shows the drawn route and its length under the place', () {
    final plan = RouteEventPlan.socialRun.copyWith(
      path: const [
        RoutePoint(latitude: 19.0, longitude: 72.8),
        RoutePoint(latitude: 19.01, longitude: 72.8),
        RoutePoint(latitude: 19.02, longitude: 72.8),
      ],
    );
    final state = stateOf(
      buildEvent(
        startTime: start,
        eventFormat: EventFormatSnapshot.fromActivityKind(
          ActivityKind.socialRun,
          activityDetails: {'routePlan': plan.toJson()},
        ),
      ),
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

  test("offers a review to write, or the guest's own to edit", () {
    final none = stateFor(canWriteReview: true).reviews!;
    expect(none.items, isEmpty);
    expect(none.writeLabel, l10n.reviewsReviewsSectionLabelWriteAReview);

    final mine = buildReview(rating: 4);
    final own = stateFor(
      canWriteReview: true,
      currentUid: 'runner-1',
      published: [
        mine,
        buildReview(id: 'r2', reviewerUserId: 'runner-2'),
      ],
      actionable: [mine],
    ).reviews!;
    expect(own.writeLabel, l10n.reviewsReviewsSectionLabelEditYourReview);
    expect(own.items.first.rating, '★ 4');
    expect(own.items.map((item) => item.review?.id), [mine.id, null]);
  });

  test('a review just written shows before the record has it', () {
    final mine = buildReview(id: 'new', rating: 3);
    final reviews = stateFor(
      canWriteReview: true,
      currentUid: 'runner-1',
      published: [buildReview(id: 'r2', reviewerUserId: 'runner-2')],
      actionable: [mine],
    ).reviews!;

    expect(reviews.items, hasLength(2));
    expect(reviews.items.first.review, mine);
  });

  test("lists the organizer's coming events as the record orders them", () {
    Event other(String id, int days) => buildEvent(
      id: id,
      startTime: now.add(Duration(days: days)),
      endTime: now.add(Duration(days: days, hours: 2)),
    );
    final more = stateFor(
      moreEvents: [other('past', -3), other('e1', 1), other('e2', 2)],
    ).more!;

    expect(more.title, 'More from Stride Social');
    expect(more.events.map((item) => item.event.eventId), ['e1', 'e2']);
  });
}
