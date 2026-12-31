import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventDiscoveryQuery', () {
    test(
      'normalizes market and sorts activity filters for stable families',
      () {
        final now = DateTime(2026, 5, 26, 10);
        final left = EventDiscoveryQuery.forCity(
          marketId: ' IN-MH-MUMBAI ',
          startAt: now,
          activityKinds: const [ActivityKind.yoga, ActivityKind.running],
        );
        final right = EventDiscoveryQuery.forCity(
          marketId: 'in-mh-mumbai',
          startAt: now,
          activityKinds: const [ActivityKind.running, ActivityKind.yoga],
        );

        expect(left, right);
        expect(left.hashCode, right.hashCode);
        expect(left.marketId, 'in-mh-mumbai');
        expect(left.activityKinds, [ActivityKind.running, ActivityKind.yoga]);
      },
    );
  });

  group('ExploreSearchEventsQuery', () {
    test('keeps rank order, drops blanks and repeats, caps at one read', () {
      final query = ExploreSearchEventsQuery([
        ' b ',
        'a',
        'b',
        '',
        for (var i = 0; i < 40; i += 1) 'e$i',
      ]);

      expect(query.eventIds.take(3), ['b', 'a', 'e0']);
      expect(query.eventIds, hasLength(30));
      expect(query, ExploreSearchEventsQuery(['b', 'a', ...query.eventIds]));
      expect(
        ExploreSearchEventsQuery(const ['a', 'b']),
        isNot(ExploreSearchEventsQuery(const ['b', 'a'])),
      );
    });
  });

  group('EventDiscoveryRepository', () {
    test(
      'queries indexed discovery fields before exact distance post-filtering',
      () async {
        final firestore = FakeFirebaseFirestore();
        final repository = EventDiscoveryRepository(firestore);
        final now = DateTime(2026, 5, 26, 10);
        final matchingEvent = buildEvent(
          id: 'event-matching',
          organizerId: 'club-a',
          startTime: now.add(const Duration(days: 1)),
          startingPointLat: 19.001,
          startingPointLng: 72.001,
          eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.yoga),
        );
        final farEvent = buildEvent(
          id: 'event-far',
          organizerId: 'club-a',
          startTime: now.add(const Duration(days: 1)),
          startingPointLat: 19.2,
          startingPointLng: 72.2,
          eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.yoga),
        );
        final otherCityEvent = buildEvent(
          id: 'event-other-city',
          organizerId: 'club-b',
          startTime: now.add(const Duration(days: 1)),
          startingPointLat: 19.001,
          startingPointLng: 72.001,
          eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.yoga),
        );
        final wrongActivityEvent = buildEvent(
          id: 'event-wrong-activity',
          organizerId: 'club-a',
          startTime: now.add(const Duration(days: 1)),
          startingPointLat: 19.001,
          startingPointLng: 72.001,
          eventFormat: EventFormatSnapshot.fromActivityKind(
            ActivityKind.dinner,
          ),
        );
        final fullEvent = buildEvent(
          id: 'event-full',
          organizerId: 'club-a',
          startTime: now.add(const Duration(days: 1)),
          startingPointLat: 19.001,
          startingPointLng: 72.001,
          eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.yoga),
          bookedCount: 20,
        );
        await _seedDiscoverableEvent(firestore, matchingEvent);
        await _seedDiscoverableEvent(firestore, farEvent);
        await _seedDiscoverableEvent(
          firestore,
          otherCityEvent,
          marketId: 'in-dl-delhi-ncr',
        );
        await _seedDiscoverableEvent(firestore, wrongActivityEvent);
        await _seedDiscoverableEvent(
          firestore,
          fullEvent,
          availability: 'full',
          hasOpenSpots: false,
        );

        final events = await repository.fetchDiscoverableEvents(
          EventDiscoveryQuery.forCity(
            marketId: 'in-mh-mumbai',
            startAt: now,
            endBefore: now.add(const Duration(days: 7)),
            activityKinds: const [ActivityKind.yoga],
            center: const LocationCoordinate(19, 72),
            maxDistanceKm: 3,
            availabilityFilter: EventDiscoveryAvailabilityFilter.open,
          ),
        );

        expect(events.map((event) => event.id), ['event-matching']);
      },
    );

    test(
      'only listed public copies are read, before decoding and pagination',
      () async {
        final firestore = FakeFirebaseFirestore();
        final repository = EventDiscoveryRepository(firestore);
        final now = DateTime(2030);
        final published = buildEvent(
          id: 'published',
          startTime: now.add(const Duration(days: 2)),
        );
        final legacy = buildEvent(
          id: 'legacy',
          startTime: now.add(const Duration(days: 1)),
        );
        await _seedDiscoverableEvent(firestore, published);
        await _seedDiscoverableEvent(firestore, legacy, legacy: true);
        final privateData =
            (await firestore.collection('publicEvents').doc(legacy.id).get())
                .data()!;
        privateData['publicationState'] = 'private';
        privateData.remove('endTime');
        privateData.remove('meetingLocation');
        await firestore
            .collection('publicEvents')
            .doc('private')
            .set(privateData);
        final page = await repository.fetchDiscoverableEventsPage(
          EventDiscoveryQuery.forCity(
            marketId: 'in-mh-mumbai',
            startAt: now,
            limit: 1,
          ),
        );
        expect(page.items.map((event) => event.id), ['published']);
        expect(page.hasMore, isFalse);
      },
    );

    test('asks for listed copies, so link-only events never list', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = EventDiscoveryRepository(firestore);
      final now = DateTime(2030);
      final listed = buildEvent(
        id: 'listed',
        startTime: now.add(const Duration(days: 1)),
      );
      final linkOnly = buildEvent(
        id: 'link-only',
        startTime: now.add(const Duration(days: 2)),
      );
      await _seedDiscoverableEvent(firestore, listed);
      await _seedDiscoverableEvent(firestore, linkOnly);
      await firestore.collection('publicEvents').doc(linkOnly.id).update({
        'listing': 'link',
      });

      final events = await repository.fetchDiscoverableEvents(
        EventDiscoveryQuery.forCity(marketId: 'in-mh-mumbai', startAt: now),
      );
      final hits = await repository
          .watchSearchHitEvents(
            ExploreSearchEventsQuery(['listed', 'link-only']),
          )
          .first;

      expect(events.map((event) => event.id), ['listed']);
      expect(hits.map((event) => event.id), ['listed']);
    });

    test('returns synthetic events for the feed to gate by booking', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = EventDiscoveryRepository(firestore);
      final now = DateTime(2026, 5, 26, 10);
      final syntheticEvent = buildEvent(
        id: 'synthetic-event',
        synthetic: true,
        seedPrefix: 'cross_paths_mumbai_qa',
        startTime: now.add(const Duration(days: 1)),
      );
      await _seedDiscoverableEvent(firestore, syntheticEvent);
      await firestore.collection('publicEvents').doc(syntheticEvent.id).update({
        'synthetic': true,
        'seedPrefix': 'cross_paths_mumbai_qa',
      });

      final events = await repository.fetchDiscoverableEvents(
        EventDiscoveryQuery.forCity(marketId: 'in-mh-mumbai', startAt: now),
      );

      expect(events.map((event) => event.id), ['synthetic-event']);
      expect(events.single.synthetic, isTrue);
    });

    test(
      'watchSearchHitEvents reads published hits and skips the rest',
      () async {
        final firestore = FakeFirebaseFirestore();
        final repository = EventDiscoveryRepository(firestore);
        final now = DateTime(2026, 5, 26, 10);
        final first = buildEvent(
          id: 'hit-1',
          startTime: now.add(const Duration(days: 1)),
        );
        final second = buildEvent(
          id: 'hit-2',
          startTime: now.add(const Duration(days: 2)),
        );
        final unpublished = buildEvent(
          id: 'hit-unpublished',
          startTime: now.add(const Duration(days: 3)),
        );
        await _seedDiscoverableEvent(firestore, first);
        await _seedDiscoverableEvent(firestore, second);
        await _seedDiscoverableEvent(firestore, unpublished, legacy: true);
        await _seedDiscoverableEvent(
          firestore,
          buildEvent(id: 'not-a-hit', startTime: now),
        );

        final events = await repository
            .watchSearchHitEvents(
              ExploreSearchEventsQuery(const [
                'hit-2',
                'hit-missing',
                'hit-unpublished',
                'hit-1',
              ]),
            )
            .first;

        expect(events.map((event) => event.id).toSet(), {'hit-1', 'hit-2'});
      },
    );

    test('watchSearchHitEvents reads nothing for no hits', () async {
      final repository = EventDiscoveryRepository(FakeFirebaseFirestore());

      expect(
        await repository
            .watchSearchHitEvents(ExploreSearchEventsQuery(const []))
            .first,
        isEmpty,
      );
    });

    test('provider builds a repository from Firebase providers', () async {
      final firestore = FakeFirebaseFirestore();
      final event = buildEvent(
        id: 'event-provider',
        organizerId: 'club-provider',
        startTime: DateTime(2026, 5, 27, 10),
        startingPointLat: 19.001,
        startingPointLng: 72.001,
      );
      await _seedDiscoverableEvent(firestore, event);
      final container = ProviderContainer(
        overrides: [firebaseFirestoreProvider.overrideWithValue(firestore)],
      );
      addTearDown(container.dispose);

      final results = await container.read(
        discoverableEventsProvider(
          EventDiscoveryQuery.forCity(
            marketId: 'in-mh-mumbai',
            startAt: DateTime(2026, 5, 26),
            endBefore: DateTime(2026, 6),
          ),
        ).future,
      );

      expect(results.map((event) => event.id), ['event-provider']);
    });

    test('uses viewer cohort indexes for open-slot discovery', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = EventDiscoveryRepository(firestore);
      final now = DateTime(2026, 5, 26, 10);
      final matchingEvent = buildEvent(
        id: 'event-open-for-men',
        organizerId: 'club-a',
        startTime: now.add(const Duration(days: 1)),
      );
      final blockedEvent = buildEvent(
        id: 'event-open-for-women',
        organizerId: 'club-a',
        startTime: now.add(const Duration(days: 1)),
      );
      await _seedDiscoverableEvent(
        firestore,
        matchingEvent,
        openCohorts: const ['menInterestedInWomen'],
      );
      await _seedDiscoverableEvent(
        firestore,
        blockedEvent,
        openCohorts: const ['womenInterestedInMen'],
      );

      final events = await repository.fetchDiscoverableEvents(
        EventDiscoveryQuery.forCity(
          marketId: 'in-mh-mumbai',
          startAt: now,
          availabilityFilter: EventDiscoveryAvailabilityFilter.open,
          viewerCohortId: 'menInterestedInWomen',
        ),
      );

      expect(events.map((event) => event.id), ['event-open-for-men']);

      // The stored groups can lag a booking; the public copy does not.
      await firestore
          .collection('publicEvents')
          .doc('event-open-for-men')
          .update({
            'fullGenders': ['man'],
          });
      expect(
        await repository.fetchDiscoverableEvents(
          EventDiscoveryQuery.forCity(
            marketId: 'in-mh-mumbai',
            startAt: now,
            availabilityFilter: EventDiscoveryAvailabilityFilter.open,
            viewerCohortId: 'menInterestedInWomen',
          ),
        ),
        isEmpty,
      );
    });

    test('does not narrow general discovery by viewer cohort', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = EventDiscoveryRepository(firestore);
      final now = DateTime(2026, 5, 26, 10);
      final event = buildEvent(
        id: 'event-visible-in-general-feed',
        organizerId: 'club-a',
        startTime: now.add(const Duration(days: 1)),
      );
      await _seedDiscoverableEvent(
        firestore,
        event,
        openCohorts: const ['womenInterestedInMen'],
      );

      final events = await repository.fetchDiscoverableEvents(
        EventDiscoveryQuery.forCity(
          marketId: 'in-mh-mumbai',
          startAt: now,
          viewerCohortId: 'menInterestedInWomen',
        ),
      );

      expect(events.map((event) => event.id), [
        'event-visible-in-general-feed',
      ]);
    });

    test('cursor pages advance through Anytime discovery', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = EventDiscoveryRepository(firestore);
      final now = DateTime(2026, 5, 26, 10);
      for (var day = 1; day <= 3; day += 1) {
        await _seedDiscoverableEvent(
          firestore,
          buildEvent(
            id: 'event-$day',
            organizerId: 'club-a',
            startTime: now.add(Duration(days: day)),
          ),
        );
      }
      final query = EventDiscoveryQuery.forCity(
        marketId: 'in-mh-mumbai',
        startAt: now,
        limit: 2,
      );

      final first = await repository.fetchDiscoverableEventsPage(query);
      final second = await repository.fetchDiscoverableEventsPage(
        query,
        startAfter: first.nextCursor,
      );

      expect(first.items.map((event) => event.id), ['event-1', 'event-2']);
      expect(first.hasMore, isTrue);
      expect(second.items.map((event) => event.id), ['event-3']);
      expect(second.hasMore, isFalse);
    });

    test('unlabelled events do not consume discovery cursor slots', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = EventDiscoveryRepository(firestore);
      final now = DateTime(2026, 5, 26, 10);
      final legacy = buildEvent(
        id: 'legacy-first',
        startTime: now.add(const Duration(hours: 1)),
      );
      final public = buildEvent(
        id: 'published-second',
        startTime: now.add(const Duration(hours: 2)),
      );
      await _seedDiscoverableEvent(firestore, legacy, legacy: true);
      await _seedDiscoverableEvent(firestore, public);
      final query = EventDiscoveryQuery.forCity(
        marketId: 'in-mh-mumbai',
        startAt: now,
        limit: 1,
      );
      final first = await repository.fetchDiscoverableEventsPage(query);
      expect(first.items.map((event) => event.id), ['published-second']);
      expect(first.hasMore, isFalse);
      expect(first.nextCursor, isNull);
    });
  });
}

Future<void> _seedDiscoverableEvent(
  FakeFirebaseFirestore firestore,
  Event event, {
  String cityName = 'mumbai',
  String marketId = 'in-mh-mumbai',
  String availability = 'open',
  bool hasOpenSpots = true,
  List<String> openCohorts = const [
    'menInterestedInWomen',
    'womenInterestedInMen',
    'queerOrOpen',
    'nonBinaryOrOther',
  ],
  List<String> waitlistCohorts = const [],
  bool legacy = false,
}) {
  final latitude = event.effectiveStartingPointLat;
  final longitude = event.effectiveStartingPointLng;
  // Explore reads the public copies, which always carry listing; a legacy
  // record without publication or listing is never listed.
  final json = event.toJson();
  if (legacy) json.remove('listing');
  return firestore.collection('publicEvents').doc(event.id).set({
    ...json,
    if (!legacy) 'publicationState': 'published',
    'discoveryCityName': cityName,
    'discoveryMarketId': marketId,
    'discoveryActivityKind': event.activityKind.name,
    'discoveryGeoCell': _serverGeoCell(
      latitude: latitude!,
      longitude: longitude!,
    ),
    'discoveryHasOpenSpots': hasOpenSpots,
    'discoveryAvailability': availability,
    'discoveryOpenCohorts': openCohorts,
    'discoveryWaitlistCohorts': waitlistCohorts,
    'discoveryInviteRequired': false,
    'discoveryMembershipRequired': false,
    'discoveryManualApprovalRequired': false,
    'discoveryMinAge': event.constraints.minAge,
    'discoveryMaxAge': event.constraints.maxAge,
  });
}

/// The cell the server writes on a listed event (`eventDiscoveryGeoCell` in
/// `functions/src/domain/events/eventDiscoveryProjection.ts`).
String _serverGeoCell({required double latitude, required double longitude}) =>
    '${(latitude / 0.08).floor()}:${(longitude / 0.08).floor()}';
