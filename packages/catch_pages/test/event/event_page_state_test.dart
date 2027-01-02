import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/public_page_layout.dart';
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
      currentUid: currentUid,
    );
  }

  test('leaves out the sections the event has nothing for', () {
    final state = stateFor();

    expect(EventPageSection.values.where(state.shows), [
      EventPageSection.facts,
      EventPageSection.description,
      EventPageSection.gettingThere,
    ]);
    expect(state.organizer.name, 'Stride Social');
  });

  test('shows the plan unless the host keeps it from guests', () {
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
    );

    expect(stateOf(event.copyWith(planVisibleToGuests: false)).plan, isNull);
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

  test('explains the waitlist only to a guest who finds the event full', () {
    final full = buildEvent(startTime: start, bookedCount: 20);
    List<String> labels({EventPageStatus? status}) => [
      for (final note in eventPageStateFrom(
        page: buildEventPage(full, organizer: buildOrganizer()),
        event: full,
        l10n: l10n,
        now: now,
        status: status,
      ).goodToKnow)
        note.label,
    ];

    expect(labels(), contains(l10n.eventPageWaitlistTitle));
    expect(
      labels(
        status: const EventPageStatus(
          kind: EventPageStatusKind.booked,
          title: 'Booked',
        ),
      ),
      isNot(contains(l10n.eventPageWaitlistTitle)),
    );
    expect(
      stateFor(bookedCount: 3).goodToKnow.map((note) => note.label),
      isNot(contains(l10n.eventPageWaitlistTitle)),
    );
  });

  group('how the event stands for a guest', () {
    EventPageStatus? standing(
      EventParticipationStatus? status, {
      Event? event,
      DateTime? at,
      EventWaitlistOfferStatus? offer,
      bool approvedToBook = false,
      bool canReview = false,
      bool hasReviewed = false,
    }) {
      final subject =
          event ??
          buildEvent(
            startTime: start,
            endTime: start.add(const Duration(hours: 2)),
          );
      return eventPageStatusFrom(
        event: subject,
        participation: status == null
            ? null
            : buildEventParticipation(
                event: subject,
                uid: 'runner-1',
                status: status,
                waitlistOfferStatus: offer,
                waitlistOfferExpiresAt: offer == null
                    ? null
                    : now.add(const Duration(hours: 3)),
              ),
        now: at ?? now,
        l10n: l10n,
        approvedToBook: approvedToBook,
        canReview: canReview,
        hasReviewed: hasReviewed,
      );
    }

    final after = start.add(const Duration(hours: 3));
    final during = start.add(const Duration(minutes: 30));

    test('says nothing to someone who can simply book', () {
      expect(standing(null), isNull);
      expect(standing(EventParticipationStatus.cancelled), isNull);
    });

    test('booked, checking in, then checked in', () {
      final booked = standing(EventParticipationStatus.signedUp)!;
      expect(booked.kind, EventPageStatusKind.booked);
      expect(booked.title, l10n.eventPageBookedTitle);
      expect(booked.body, isNull);
      expect(
        standing(
          EventParticipationStatus.signedUp,
          at: start.subtract(const Duration(minutes: 5)),
        )!.body,
        l10n.eventPageBookedCheckIn,
      );
      expect(
        standing(EventParticipationStatus.attended, at: during)!.title,
        l10n.eventPageCheckedInTitle,
      );
    });

    test('an offered place says how long it is held, and can be booked', () {
      final offer = standing(
        EventParticipationStatus.waitlisted,
        offer: EventWaitlistOfferStatus.active,
      )!;
      expect(offer.kind.canBook, isTrue);
      expect(offer.body, contains('12:00 PM'));

      // The place went with the time, before the server says so and after.
      for (final ranOut in [
        standing(
          EventParticipationStatus.waitlisted,
          offer: EventWaitlistOfferStatus.active,
          at: now.add(const Duration(hours: 4)),
          event: buildEvent(startTime: start.add(const Duration(days: 1))),
        ),
        standing(
          EventParticipationStatus.waitlisted,
          offer: EventWaitlistOfferStatus.expired,
        ),
      ]) {
        expect(ranOut?.kind, EventPageStatusKind.waitlisted);
        expect(ranOut?.body, l10n.eventPageOfferExpired);
      }
    });

    test('a waiting guest is told how places open for this event', () {
      Event waiting(EventWaitlistMode mode) => buildEvent(
        startTime: start,
        eventPolicy: EventPolicyBundle(
          admissionPolicy: EventAdmissionPolicy.open(
            capacityLimit: 12,
            waitlistPolicy: EventWaitlistPolicy(mode: mode),
          ),
          pricingPolicy: const EventPricingPolicy.fixed(MoneyAmount.inPaise(0)),
        ),
      );
      final inOrder = standing(
        EventParticipationStatus.waitlisted,
        event: waiting(EventWaitlistMode.rankedOffer),
      )!;
      final together = standing(
        EventParticipationStatus.waitlisted,
        event: waiting(EventWaitlistMode.broadcastFirstComeFirstServed),
      )!;
      expect(inOrder.kind, EventPageStatusKind.waitlisted);
      expect(inOrder.kind.canBook, isFalse);
      expect(inOrder.body, l10n.eventPageWaitlistedInOrder);
      expect(together.body, contains('told at the same time'));
    });

    test('a request waits for the organizer, then can be booked', () {
      final event = buildEvent(
        startTime: start,
        eventPolicy: EventPolicyBundle.requestToJoinEvent(
          capacityLimit: 12,
          basePriceInPaise: 0,
        ),
      );
      final requested = standing(
        EventParticipationStatus.waitlisted,
        event: event,
      )!;
      final approved = standing(
        EventParticipationStatus.waitlisted,
        event: event,
        approvedToBook: true,
      )!;
      expect(requested.kind, EventPageStatusKind.requested);
      expect(requested.title, l10n.eventPageRequestedTitle);
      expect(approved.title, l10n.eventPageApprovedTitle);
      expect(approved.kind.canBook, isTrue);
    });

    test('under way, over and cancelled', () {
      expect(standing(null, at: during)!.kind, EventPageStatusKind.started);
      expect(standing(null, at: after)!.kind, EventPageStatusKind.ended);
      final cancelled = standing(
        EventParticipationStatus.signedUp,
        event: buildEvent(
          startTime: start,
          status: EventLifecycleStatus.cancelled,
        ),
      )!;
      expect(cancelled.kind.isOver, isTrue);
      expect(cancelled.body, l10n.eventPageCancelledNote);
    });

    test('asks a guest who went for a review, or offers to edit theirs', () {
      EventPageStatus went({bool canReview = true, bool hasReviewed = false}) =>
          standing(
            EventParticipationStatus.attended,
            at: after,
            canReview: canReview,
            hasReviewed: hasReviewed,
          )!;
      expect(went().title, l10n.eventPageAttendedAsk);
      expect(went().reviewLabel, l10n.reviewsReviewsSectionLabelWriteAReview);
      expect(went(hasReviewed: true).title, l10n.eventPageAttendedTitle);
      expect(
        went(hasReviewed: true).reviewLabel,
        l10n.reviewsReviewsSectionLabelEditYourReview,
      );
      expect(went(canReview: false).reviewLabel, isNull);
    });
  });

  test('a price the host still hides has no per-place note', () {
    final event = buildEvent(
      startTime: start,
      priceInPaise: 49900,
    ).copyWith(priceHiddenUntilBookingOpens: true);
    final state = stateOf(event);

    expect(state.price.label, 'Price when booking opens');
    expect(state.price.unit, isNull);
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

  test('counts who is going and what is left, in one place each', () {
    final state = stateFor(bookedCount: 3);

    expect(state.goingCount, 3);
    expect(state.price.places, '17 places left');
    expect(state.price.scarce, isFalse);
    expect(stateFor(bookedCount: 18).price.scarce, isTrue);
    expect(stateFor(bookedCount: 20).price.places, l10n.organizerPageFull);
  });

  test('a review the viewer may act on carries itself', () {
    final mine = buildReview(rating: 4);
    final reviews = stateFor(
      currentUid: 'runner-1',
      published: [
        mine,
        buildReview(id: 'r2', reviewerUserId: 'runner-2'),
      ],
      actionable: [mine],
    ).reviews;

    expect(reviews.first.rating, '4 stars');
    expect(reviews.map((item) => item.review?.id), [mine.id, null]);
  });

  test('an edit or a reply just written shows before the record has it', () {
    final listed = buildReview(rating: 4);
    final reviews = stateFor(
      published: [listed],
      actionable: [
        listed.copyWith(
          rating: 5,
          comment: 'Even better the second time.',
          ownerResponse: ReviewOwnerResponse(
            hostUserId: 'host-1',
            hostName: 'Asha',
            message: 'See you next week.',
            createdAt: now,
            updatedAt: now,
          ),
        ),
      ],
    ).reviews;

    expect(reviews.single.rating, '5 stars');
    expect(reviews.single.body, 'Even better the second time.');
    expect(reviews.single.reply, contains('See you next week.'));
    expect(reviews.single.meta, isNot(contains('See you')));
  });

  test('a review just written shows before the record has it', () {
    final mine = buildReview(id: 'new', rating: 3);
    final reviews = stateFor(
      currentUid: 'runner-1',
      published: [buildReview(id: 'r2', reviewerUserId: 'runner-2')],
      actionable: [mine],
    ).reviews;

    expect(reviews, hasLength(2));
    expect(reviews.first.review, mine);
  });

  test("lists the organizer's other coming events, never this one", () {
    Event other(String id, int days) => buildEvent(
      id: id,
      startTime: now.add(Duration(days: days)),
      endTime: now.add(Duration(days: days, hours: 2)),
    );
    final more = stateFor(
      moreEvents: [
        other('past', -3),
        other('event-1', 5),
        other('e1', 1),
        other('e2', 2),
      ],
    ).more;

    expect(more.map((item) => item.event.eventId), ['e1', 'e2']);
  });

  test('the welcome is in the words of the activity', () {
    String titleFor(ActivityKind kind) {
      final event = buildEvent(
        eventFormat: EventFormatSnapshot.fromActivityKind(kind),
      );
      return eventPageStateFrom(
        page: buildEventPage(event),
        event: event,
        l10n: l10n,
        now: DateTime(2026),
      ).welcomeTitle;
    }

    // The website's eventPageModel.test.tsx holds the same pairs.
    expect(titleFor(ActivityKind.dinner), 'You won’t be sitting alone.');
    expect(titleFor(ActivityKind.pubQuiz), 'You won’t be sitting alone.');
    expect(titleFor(ActivityKind.socialRun), 'You won’t be running alone.');
    expect(titleFor(ActivityKind.pickleball), 'You won’t be playing alone.');
    expect(titleFor(ActivityKind.barCrawl), 'You won’t be on your own.');
    expect(titleFor(ActivityKind.yoga), 'You won’t be on your own.');
  });
}
