import 'dart:async';

import 'package:catch_events/data/event_publication_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_publish_body.dart';
import 'package:catch_host_app/events/event_publish_controller.dart';
import 'package:catch_host_app/events/event_publish_screen.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/event_setup_views.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

const _request = HostEventRequest(organizerId: 'club-1', eventId: 'event-1');
final _now = DateTime(2026, 9, 15, 12);
final _start = _now.add(const Duration(days: 2)).millisecondsSinceEpoch;
const _hour = Duration.millisecondsPerHour;

PrivateEventBasicSummary _summary({
  String status = 'active',
  String publicationState = 'private',
  List<String> missing = const [],
  int setupRevision = 4,
  int? startsAt,
  int? endsAt,
  PrivateEventSettings settings = const PrivateEventSettings(),
}) => PrivateEventBasicSummary(
  eventId: 'event-1',
  organizerId: 'club-1',
  setupRevision: setupRevision,
  name: 'Trivia',
  city: const EventSetupCity(cityId: 'in-mh-mumbai', marketId: 'in-mh-mumbai'),
  localDate: '2026-09-17',
  localStartTime: '19:30',
  timezone: 'Asia/Kolkata',
  startTimeMillis: startsAt ?? _start,
  status: status,
  publicationState: publicationState,
  publicationReadiness: EventPublicationReadiness(
    canPublish: publicationState == 'private' && missing.isEmpty,
    missing: missing,
  ),
  setupDefaults: const {},
  detailsConfigured: true,
  eventPreferences: null,
  eventDetails: PrivateEventDetailsSnapshot(endTimeMillis: endsAt),
  eventSettings: settings,
);

/// The publication calls, answered when the test says so.
class _Publications implements EventPublicationRepository {
  final sent = <EventPublicationRequest>[];
  final _answers = <Completer<EventPublicationReceipt>>[];

  void answer({required int setupRevision}) => _answers
      .removeAt(0)
      .complete(
        EventPublicationReceipt(
          eventId: 'event-1',
          setupRevision: setupRevision,
          publicationState:
              sent[sent.length - 1 - _answers.length].publicationState,
          replayed: false,
        ),
      );

  void fail() => _answers.removeAt(0).completeError(StateError('offline'));

  @override
  Future<EventPublicationReceipt> set(EventPublicationRequest request) {
    sent.add(request);
    _answers.add(Completer());
    return _answers.last.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Object> _overrides(Stream<PrivateEventBasicSummary> events) => [
  appClockProvider.overrideWithValue(AppClock.custom(() => _now)),
  privateEventSetupViewProvider(
    organizerId: 'club-1',
    eventId: 'event-1',
  ).overrideWith((ref) => events.map(eventSetupViewOf)),
  managerEventSetupDefaultsViewProvider('club-1').overrideWith(
    (ref) => Stream.value(
      managerDefaultsViewOf(
        ManagerEventSetupDefaults(
          organizerId: 'club-1',
          cityId: 'in-mh-mumbai',
          marketId: 'in-mh-mumbai',
          timezone: 'Asia/Kolkata',
          organizerDefaultsRevision: 1,
          basicsReviewedHash: 'a' * 64,
          preferencesRevision: 1,
          preferences: const ManagerEventSetupPreferences(),
          preferencesHash: 'a' * 64,
          reviewedDefaultsHash: 'a' * 64,
        ),
      ),
    ),
  ),
];

Future<HostEventPublishState> _stateOf(PrivateEventBasicSummary summary) async {
  final container = ProviderContainer.test(
    overrides: _overrides(Stream.value(summary)).cast(),
  );
  final state = Completer<HostEventPublishState>();
  container.listen(hostEventPublishControllerProvider(_request), (_, next) {
    if (next.status == HostEventPublishStatus.ready && !state.isCompleted) {
      state.complete(next);
    }
  }, fireImmediately: true);
  return state.future;
}

Finder _row(String id) =>
    find.byKey(ValueKey<String>('host-event-publish-$id'));

CatchChoiceRow _choice(WidgetTester tester, String id) =>
    tester.widget<CatchChoiceRow>(_row(id));

void main() {
  group('what locks who can find it', () {
    for (final (name, summary, lock) in [
      ('ready to publish', _summary(), null),
      (
        'published',
        _summary(publicationState: 'published', missing: const ['venue']),
        null,
      ),
      (
        'canceled',
        _summary(status: 'cancelled', missing: const ['futureActive', 'venue']),
        HostEventPublishLock.canceled,
      ),
      (
        'started',
        _summary(missing: const ['futureActive', 'organizerVisibility']),
        HostEventPublishLock.started,
      ),
      (
        'a hidden page',
        _summary(missing: const ['organizerVisibility', 'venue']),
        HostEventPublishLock.organizerPage,
      ),
      (
        'details missing',
        _summary(missing: const ['description', 'venue']),
        HostEventPublishLock.details,
      ),
    ]) {
      test(name, () async {
        expect((await _stateOf(summary)).publishLock, lock);
      });
    }
  });

  group('what locks who can book', () {
    final now = _now.millisecondsSinceEpoch;
    for (final (name, summary, lock) in [
      ('an event to come', _summary(), null),
      (
        'an event that is on',
        _summary(
          publicationState: 'published',
          startsAt: now - _hour,
          endsAt: now + _hour,
        ),
        null,
      ),
      (
        'canceled',
        _summary(status: 'cancelled'),
        HostEventBookingLock.canceled,
      ),
      (
        'over',
        _summary(startsAt: now - 3 * _hour, endsAt: now - _hour),
        HostEventBookingLock.over,
      ),
      (
        'sold on another page',
        _summary(
          settings: const PrivateEventSettings(
            externalBookingUrl: 'https://tickets.example.com/trivia',
          ),
        ),
        HostEventBookingLock.soldElsewhere,
      ),
    ]) {
      test(name, () async {
        expect((await _stateOf(summary)).bookingLock, lock);
      });
    }
  });

  group('a locked question', () {
    for (final (lock, line) in [
      (
        HostEventPublishLock.canceled,
        'This event is canceled, so it can’t be published.',
      ),
      (
        HostEventPublishLock.started,
        'This event has already started, so it can’t be published.',
      ),
      (
        HostEventPublishLock.organizerPage,
        'Your page is hidden on ${Brand.name}, so this event can’t be published.',
      ),
      (
        HostEventPublishLock.details,
        'Finish the event’s details to publish it.',
      ),
    ]) {
      testWidgets('who can find it says why: ${lock.name}', (tester) async {
        await pumpOrganizerBody(
          tester,
          HostEventPublishBody(
            state: HostEventPublishState(
              status: HostEventPublishStatus.ready,
              publishLock: lock,
            ),
            onVisibility: (_) => fail('A locked choice was saved'),
            onBookingMode: (_) {},
            onRetry: () {},
          ),
        );
        expect(find.text(line), findsOneWidget);
        for (final id in ['everyone', 'link', 'team']) {
          expect(_choice(tester, id).onTap, isNull);
        }
        expect(_choice(tester, 'team').selected, isTrue);
        // The other question stays open.
        expect(_choice(tester, 'book-ask').onTap, isNotNull);
      });
    }

    for (final (lock, line) in [
      (
        HostEventBookingLock.canceled,
        'This event is canceled, so booking stays as it was.',
      ),
      (
        HostEventBookingLock.over,
        'This event is over, so booking stays as it was.',
      ),
      (
        HostEventBookingLock.soldElsewhere,
        'Guests book this event on another page. Choose who can book there.',
      ),
    ]) {
      testWidgets('who can book says why: ${lock.name}', (tester) async {
        await pumpOrganizerBody(
          tester,
          HostEventPublishBody(
            state: HostEventPublishState(
              status: HostEventPublishStatus.ready,
              published: true,
              bookingMode: HostEventBookingMode.followersFirst,
              bookingLock: lock,
            ),
            onVisibility: (_) {},
            onBookingMode: (_) => fail('A locked choice was saved'),
            onRetry: () {},
          ),
        );
        expect(find.text(line), findsOneWidget);
        for (final id in ['book-anyone', 'book-followers', 'book-ask']) {
          expect(_choice(tester, id).onTap, isNull);
        }
        expect(_choice(tester, 'book-followers').selected, isTrue);
        expect(_choice(tester, 'team').onTap, isNotNull);
      });
    }
  });

  testWidgets(
    'a pick shows at once, waits for its save and survives a failure',
    (tester) async {
      final events = StreamController<PrivateEventBasicSummary>.broadcast();
      addTearDown(events.close);
      final calls = _Publications();
      await pumpEventsTestApp(
        tester,
        const HostEventPublishScreen(request: _request),
        overrides: [
          ..._overrides(events.stream),
          eventPublicationRepositoryProvider.overrideWithValue(calls),
        ],
      );
      await tester.pump();
      events.add(_summary(publicationState: 'published'));
      await pumpFeatureUi(tester);
      expect(_choice(tester, 'everyone').selected, isTrue);

      await tester.tap(_row('link'));
      await tester.pump();
      expect(_choice(tester, 'link').selected, isTrue);
      expect(_choice(tester, 'everyone').selected, isFalse);
      expect(calls.sent.single.listing, 'link');
      // Nothing fades while it runs.
      expect(_choice(tester, 'team').onTap, isNotNull);

      calls.fail();
      await pumpFeatureUi(tester);
      expect(_choice(tester, 'everyone').selected, isTrue);
      expect(_choice(tester, 'link').selected, isFalse);
      // Why stays over the answers until the next one is given.
      final why = find.byKey(
        const ValueKey('host-event-publish-error-finding'),
      );
      await pumpFeatureUiFor(tester, const Duration(seconds: 20));
      expect(
        tester.getBottomLeft(why).dy,
        lessThanOrEqualTo(tester.getTopLeft(_row('everyone')).dy),
      );

      // The event that comes back is what holds.
      await tester.tap(_row('link'));
      await tester.pump();
      expect(why, findsNothing);
      calls.answer(setupRevision: 5);
      events.add(
        _summary(
          setupRevision: 5,
          publicationState: 'published',
          settings: const PrivateEventSettings(listing: 'link'),
        ),
      );
      await pumpFeatureUi(tester);
      expect(_choice(tester, 'link').selected, isTrue);
    },
  );

  testWidgets('a second answer waits for the first and builds on it', (
    tester,
  ) async {
    final events = StreamController<PrivateEventBasicSummary>.broadcast();
    addTearDown(events.close);
    final calls = _Publications();
    await pumpEventsTestApp(
      tester,
      const HostEventPublishScreen(request: _request),
      overrides: [
        ..._overrides(events.stream),
        eventPublicationRepositoryProvider.overrideWithValue(calls),
      ],
    );
    await tester.pump();
    events.add(_summary());
    await pumpFeatureUi(tester);

    await tester.tap(_row('everyone'));
    await tester.pump();
    await tester.ensureVisible(_row('guest-list'));
    await tester.pump();
    await tester.tap(_row('guest-list'));
    await tester.pump();
    bool shownOn() => tester.widget<CatchSettingRow>(_row('guest-list')).value!;
    expect(_choice(tester, 'everyone').selected, isTrue);
    expect(shownOn(), isFalse);
    expect(calls.sent, hasLength(1));

    // The event's own read is still at revision 4 and private.
    calls.answer(setupRevision: 5);
    await pumpFeatureUi(tester);
    expect(calls.sent, hasLength(2));
    expect(calls.sent.last.expectedSetupRevision, 5);
    expect(calls.sent.last.publicationState, 'published');
    expect(calls.sent.last.showGuestList, isFalse);
    expect(_choice(tester, 'everyone').selected, isTrue);

    // The second one fails: only it goes back, and says why.
    calls.fail();
    await pumpFeatureUi(tester);
    expect(shownOn(), isTrue);
    expect(_choice(tester, 'everyone').selected, isTrue);
    expect(
      find.byKey(const ValueKey('host-event-publish-error-guests')),
      findsOneWidget,
    );
  });

  testWidgets('each choice reads as one checked answer', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await pumpOrganizerBody(
        tester,
        HostEventPublishBody(
          state: const HostEventPublishState(
            status: HostEventPublishStatus.ready,
            published: true,
          ),
          onVisibility: (_) {},
          onRetry: () {},
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Everyone')))
          .getSemanticsData();
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(data.label, contains('On your page and in ${Brand.name} Explore'));
    } finally {
      semantics.dispose();
    }
  });
}
