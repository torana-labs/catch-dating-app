import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/read_models/host_event_summary_reads.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/events/event_close_out_controller.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_plan_controller.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_host_app/events/events_controller.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/domain/organizer_program_views.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/events/events_fixtures.dart';

final _eventsRequest = HostEventsRequest(
  organizerId: eventsOrganizerId,
  now: eventsNow,
);

HostEventRosterInsight _row(String id, HostRosterInsightSignal signal) =>
    HostEventRosterInsight(
      attendeeId: id,
      contactId: null,
      availability: HostRosterInsightAvailability.ready,
      signals: {signal},
      priorAttendedEventCount: 2,
      priorExpectedEventCount: 2,
      priorNoShowCount: 0,
      lastAttendedAt: null,
      attendanceRate: null,
      catchSpend: const [],
    );

final _insights = HostEventRosterInsights(
  eventId: tonightEvent.id,
  organizerId: eventsOrganizerId,
  cutoffAt: eventsNow,
  sourceCoverage: HostRosterInsightCoverage.exact,
  spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
  rows: [
    _row('a-dev', HostRosterInsightSignal.firstTime),
    _row('a-aanya', HostRosterInsightSignal.regular),
  ],
  computedAt: eventsNow,
);

final _attendees = [
  eventsAttendee('a-aanya', 'Aanya Sharma'),
  eventsAttendee('a-dev', 'Dev Patel', status: EventAttendeeStatus.checkedIn),
  eventsAttendee(
    'a-nikhil',
    'Nikhil Rao',
    status: EventAttendeeStatus.waitlisted,
  ),
  eventsAttendee('a-old', 'Old Guest', status: EventAttendeeStatus.cancelled),
];

EventParticipation _asked(String uid) => EventParticipation(
  id: '${tonightEvent.id}_$uid',
  eventId: tonightEvent.id,
  organizerId: eventsOrganizerId,
  uid: uid,
  status: EventParticipationStatus.waitlisted,
  createdAt: eventsNow,
  updatedAt: eventsNow,
  hostApprovalStatus: EventJoinRequestStatus.pending,
);

ProviderContainer _container(List<Override> overrides) =>
    ProviderContainer.test(overrides: overrides);

String _id(HostEventsEntry entry) => switch (entry) {
  HostEventsEventEntry(:final event) => event.id,
  HostEventsFunctionEntry(:final function) => function.functionId,
};

void main() {
  group('hostEventsController', () {
    List<Override> base(
      Stream<List<Event>> upcoming, {
      Stream<HostEventDraftWindow> drafts = const Stream.empty(),
      bool signedIn = false,
    }) => [
      watchActiveEventsForOrganizerProvider(
        ActiveOrganizerEventsQuery(
          organizerId: eventsOrganizerId,
          day: eventsNow,
        ),
      ).overrideWith((ref) => upcoming),
      if (!signedIn)
        authenticatedSessionProvider.overrideWithValue(const AsyncLoading()),
      hostEventDraftsProvider(
        eventsOrganizerId,
        _eventsRequest.day,
      ).overrideWith((ref) => drafts),
      hostEventsProgramsProvider(eventsOrganizerId).overrideWithValue([
        const OrganizerProgramListRow(
          programId: 'wedding',
          title: 'Wedding',
          kind: 'wedding',
          status: 'active',
          timezone: 'Asia/Kolkata',
          revision: 1,
          functionCount: 5,
        ),
      ]),
    ];

    test('reads loading until the coming events listener reports', () {
      final container = _container(base(const Stream.empty()));
      container.listen(hostEventsControllerProvider(_eventsRequest), (_, _) {});
      expect(
        container.read(hostEventsControllerProvider(_eventsRequest)).status,
        HostEventsStatus.loading,
      );
    });

    test('lists the coming events and the programmes; history waits for '
        'the session', () async {
      final container = _container(base(Stream.value(comingEvents)));
      container.listen(hostEventsControllerProvider(_eventsRequest), (_, _) {});
      await flushTestEventQueue();
      final state = container.read(
        hostEventsControllerProvider(_eventsRequest),
      );
      expect(state.status, HostEventsStatus.ready);
      expect(state.upcoming, comingEvents);
      expect(state.tonight(eventsNow).map(_id), [tonightEvent.id]);
      expect(state.programs!.single.title, 'Wedding');
      expect(state.historyLoading, isTrue);
      expect(state.later(eventsNow).single.entries.map(_id), [
        'supper',
        'clay',
      ]);
    });

    test('lists the drafts from their listener as they change', () async {
      final drafts = StreamController<HostEventDraftWindow>();
      addTearDown(drafts.close);
      final container = _container(
        base(Stream.value(comingEvents), drafts: drafts.stream),
      );
      container.listen(hostEventsControllerProvider(_eventsRequest), (_, _) {});
      drafts.add(const HostEventDraftWindow(events: [], hasMore: false));
      await flushTestEventQueue();
      expect(
        container.read(hostEventsControllerProvider(_eventsRequest)).drafts,
        isEmpty,
      );
      drafts.add(
        const HostEventDraftWindow(events: [draftItem], hasMore: false),
      );
      await flushTestEventQueue();
      expect(
        container
            .read(hostEventsControllerProvider(_eventsRequest))
            .drafts
            .map((draft) => draft.eventId),
        ['draft-1'],
      );
    });

    test("lists this phone's drafts the team does not have", () async {
      SharedPreferences.setMockInitialValues({});
      final phone = EventDraftRepository(ErrorLogger());
      addTearDown(phone.dispose);
      EventDraft draft(String id, {String? eventId}) => EventDraft(
        id: id,
        organizerId: eventsOrganizerId,
        savedAt: DateTime.now(),
        name: 'Rooftop Supper',
        eventCreateReceiptEventId: eventId,
      );
      await phone.saveDraft(userId: 'host-1', draft: draft('here'));
      await phone.saveDraft(
        userId: 'host-1',
        draft: draft('saved', eventId: 'event-1'),
      );
      final container = _container([
        ...base(Stream.value(comingEvents), signedIn: true),
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        eventDraftRepositoryProvider.overrideWithValue(phone),
      ]);
      container.listen(hostEventsControllerProvider(_eventsRequest), (_, _) {});
      List<String> ids() => [
        for (final draft
            in container
                .read(hostEventsControllerProvider(_eventsRequest))
                .phoneDrafts)
          draft.id,
      ];
      await flushTestEventQueue();
      expect(ids(), ['here']);

      await phone.deleteDraft(
        organizerId: eventsOrganizerId,
        userId: 'host-1',
        draftId: 'here',
      );
      await flushTestEventQueue();
      expect(ids(), isEmpty);
    });

    test('a failed drafts listener marks only drafts failed', () async {
      final container = _container(
        base(
          Stream.value(comingEvents),
          drafts: Stream.error(StateError('offline')),
        ),
      );
      container.listen(hostEventsControllerProvider(_eventsRequest), (_, _) {});
      await flushTestEventQueue();
      final state = container.read(
        hostEventsControllerProvider(_eventsRequest),
      );
      expect(state.status, HostEventsStatus.ready);
      expect(state.draftsFailed, isTrue);
      expect(state.historyFailed, isFalse);
    });

    test('a failed listener is the error state', () async {
      final container = _container(
        base(Stream<List<Event>>.error(StateError('offline'))),
      );
      container.listen(hostEventsControllerProvider(_eventsRequest), (_, _) {});
      await flushTestEventQueue();
      expect(
        container.read(hostEventsControllerProvider(_eventsRequest)).status,
        HostEventsStatus.error,
      );
    });
  });

  group('hostEventsPrograms', () {
    Map<Object?, Object?> view(
      String id, {
      String status = 'active',
      Map<String, Object?> counts = const {},
    }) => {
      'programId': id,
      'organizerId': eventsOrganizerId,
      'createdBy': 'host-1',
      'kind': 'wedding',
      'title': 'Programme $id',
      'timezone': 'Asia/Kolkata',
      'status': status,
      'startsAtMillis': 1796083200000,
      'endsAtMillis': 1796256000000,
      'revision': 3,
      'functionCount': 4,
      ...counts,
    };

    test(
      'lists the live rows with their counts, archived ones left out',
      () async {
        final container = _container([
          organizerProgramRowsStreamProvider(eventsOrganizerId).overrideWith(
            (ref) => Stream.value([
              organizerProgramListRowFromView(
                view(
                  'wedding',
                  counts: {
                    'guestCount': 120,
                    'repliedGuestCount': 60,
                    'flyingInCount': 30,
                  },
                ),
                'host-1',
              ),
              organizerProgramListRowFromView(view('new'), 'host-1'),
              organizerProgramListRowFromView(
                view('old', status: 'archived'),
                'host-1',
              ),
            ]),
          ),
        ]);
        final provider = hostEventsProgramsProvider(eventsOrganizerId);
        container.listen(provider, (_, _) {});
        expect(container.read(provider), isNull, reason: 'not read yet');
        await flushTestEventQueue();
        final rows = container.read(provider)!;
        expect(rows.map((row) => row.programId), ['wedding', 'new']);
        expect(rows.first.functionCount, 4);
        expect(rows.first.guestCount, 120);
        expect(rows.first.flyingInCount, 30);
        expect(rows.first.repliedShare, 0.5);
        expect(rows.last.guestCount, isNull, reason: 'not counted yet');
      },
    );

    test('a failed read is not the same as no programs', () async {
      final container = _container([
        organizerProgramRowsStreamProvider(
          eventsOrganizerId,
        ).overrideWith((ref) => Stream.error(StateError('denied'))),
      ]);
      final provider = hostEventsProgramsProvider(eventsOrganizerId);
      container.listen(provider, (_, _) {});
      await flushTestEventQueue();
      expect(container.read(provider), isNull);
    });
  });

  group('hostEventWorkspaceController', () {
    test('composes new faces, the plan, the door and no sales '
        'without a session', () async {
      final container = _container([
        watchEventProvider(
          tonightEvent.id,
        ).overrideWith((ref) => Stream.value(tonightEvent)),
        hostEventRosterInsightsProvider(
          tonightEvent.id,
        ).overrideWith((ref) => Stream.value(_insights)),
        watchEventSuccessPlanProvider(
          tonightEvent.id,
        ).overrideWith((ref) => Stream.value(eventsPlan())),
        hostEventWorkspaceStaffProvider(eventsRequest).overrideWith(
          (ref) async => HostEventStaffList(
            eventId: tonightEvent.id,
            members: [
              HostEventStaffMember(
                uid: 'kabir',
                displayName: 'Kabir Rao',
                phoneLastFour: '1234',
                status: HostEventStaffStatus.active,
                expiresAt: eventsDoors,
                revision: 1,
              ),
              HostEventStaffMember(
                uid: 'gone',
                displayName: 'Gone Away',
                phoneLastFour: '9999',
                status: HostEventStaffStatus.revoked,
                expiresAt: eventsDoors,
                revision: 2,
              ),
            ],
          ),
        ),
        authenticatedSessionProvider.overrideWithValue(const AsyncLoading()),
      ]);
      container.listen(
        hostEventWorkspaceControllerProvider(eventsRequest),
        (_, _) {},
      );
      await flushTestEventQueue();
      final state = container.read(
        hostEventWorkspaceControllerProvider(eventsRequest),
      );
      expect(state.status, HostEventWorkspaceStatus.ready);
      expect(state.newFaces, 1);
      expect(state.planSet, isTrue);
      expect(state.door.value, ['Kabir Rao']);
      expect(state.door.hasData, isTrue);
      expect(state.ticketSalesMinor, isNull);
    });

    test('a failed plan or team read is its own failure, and retry re-runs '
        'every read', () async {
      var planReads = 0;
      var staffReads = 0;
      final container = _container([
        watchEventProvider(
          tonightEvent.id,
        ).overrideWith((ref) => Stream.value(tonightEvent)),
        hostEventRosterInsightsProvider(
          tonightEvent.id,
        ).overrideWith((ref) => const Stream.empty()),
        watchEventSuccessPlanProvider(tonightEvent.id).overrideWith((ref) {
          planReads++;
          return Stream.error(StateError('plan'));
        }),
        hostEventWorkspaceStaffProvider(eventsRequest).overrideWith((
          ref,
        ) async {
          staffReads++;
          throw StateError('staff');
        }),
        authenticatedSessionProvider.overrideWithValue(const AsyncLoading()),
      ]);
      container.listen(
        hostEventWorkspaceControllerProvider(eventsRequest),
        (_, _) {},
      );
      await flushTestEventQueue();
      final state = container.read(
        hostEventWorkspaceControllerProvider(eventsRequest),
      );
      expect(state.status, HostEventWorkspaceStatus.ready);
      expect(state.plan.hasError, isTrue);
      expect(state.door.hasError, isTrue);
      expect(state.readyDone, 0);

      container
          .read(hostEventWorkspaceReadActionsProvider)
          .retryHostEventWorkspaceReads(eventsRequest);
      await flushTestEventQueue();
      expect(planReads, 2);
      expect(staffReads, 2);
    });

    test('an event of another organizer reads as missing', () async {
      final container = _container([
        watchEventProvider(tonightEvent.id).overrideWith(
          (ref) => Stream.value(tonightEvent.copyWith(organizerId: 'other')),
        ),
      ]);
      container.listen(
        hostEventWorkspaceControllerProvider(eventsRequest),
        (_, _) {},
      );
      await flushTestEventQueue();
      expect(
        container
            .read(hostEventWorkspaceControllerProvider(eventsRequest))
            .status,
        HostEventWorkspaceStatus.missing,
      );
    });
  });

  test('close-out counts who came and lists the unchecked by name', () async {
    final container = _container([
      watchEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(tonightEvent)),
      watchEventAttendeesProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(_attendees)),
    ]);
    container.listen(
      hostEventCloseOutControllerProvider(eventsRequest),
      (_, _) {},
    );
    await flushTestEventQueue();
    final state = container.read(
      hostEventCloseOutControllerProvider(eventsRequest),
    );
    expect(state.status, HostEventCloseOutStatus.ready);
    expect(state.came, 1);
    expect(state.booked, 2);
    expect(state.unchecked.map((a) => a.id), ['a-aanya']);
  });

  test('guests split attendees into lists and name who asked', () async {
    final container = _container([
      watchEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(tonightEvent)),
      watchEventAttendeesProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(_attendees)),
      watchEventParticipationsForEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value([_asked('u-zoya')])),
      hostEventRosterInsightsProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(_insights)),
      hostEventGuestNamesProvider(
        'u-zoya',
      ).overrideWith((ref) async => {'u-zoya': ('Zoya Merchant', null)}),
    ]);
    container.listen(
      hostEventGuestsControllerProvider(eventsRequest),
      (_, _) {},
    );
    await flushTestEventQueue();
    final state = container.read(
      hostEventGuestsControllerProvider(eventsRequest),
    );
    expect(state.status, HostEventGuestsStatus.ready);
    expect(state.listOf(HostEventGuestList.booked).map((g) => g.name), [
      'Aanya Sharma',
      'Dev Patel',
    ]);
    expect(state.listOf(HostEventGuestList.asked).single.name, 'Zoya Merchant');
    expect(state.listOf(HostEventGuestList.waitlist).single.id, 'a-nikhil');
    expect(state.listOf(HostEventGuestList.cancelled).single.id, 'a-old');
    expect(state.placesLeft, 28);
    expect(state.labels, HostEventGuestLabels.ready);
  });

  test('guests still list when their labels cannot be read', () async {
    final container = _container([
      watchEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(tonightEvent)),
      watchEventAttendeesProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(_attendees)),
      watchEventParticipationsForEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(const [])),
      hostEventRosterInsightsProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.error(StateError('no labels'))),
    ]);
    container.listen(
      hostEventGuestsControllerProvider(eventsRequest),
      (_, _) {},
    );
    await flushTestEventQueue();
    final state = container.read(
      hostEventGuestsControllerProvider(eventsRequest),
    );
    expect(state.status, HostEventGuestsStatus.ready);
    expect(state.labels, HostEventGuestLabels.unavailable);
    expect(state.listOf(HostEventGuestList.booked), hasLength(2));
  });

  for (final booked in [0, 1]) {
    test(
      'the event’s options ${booked == 0 ? 'can change before' : 'are fixed once'} '
      'anyone has booked',
      () async {
        final event = tonightEvent.copyWith(
          bookedCount: booked,
          waitlistedCount: 0,
          checkedInCount: 0,
        );
        final container = _container([
          appClockProvider.overrideWithValue(
            AppClock.custom(
              () => event.startTime.subtract(const Duration(days: 1)),
            ),
          ),
          watchEventProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(event)),
          watchEventSuccessPlanProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(eventsPlan())),
        ]);
        final plan = hostEventPlanControllerProvider(eventsRequest);
        container.listen(plan, (_, _) {});
        await flushTestEventQueue();
        expect(container.read(plan).editable, booked == 0);
      },
    );
  }

  test('the plan lists its steps from the doors and its options', () async {
    final container = _container([
      watchEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(tonightEvent)),
      watchEventSuccessPlanProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(eventsPlan())),
    ]);
    container.listen(hostEventPlanControllerProvider(eventsRequest), (_, _) {});
    await flushTestEventQueue();
    final state = container.read(
      hostEventPlanControllerProvider(eventsRequest),
    );
    expect(state.status, HostEventPlanStatus.ready);
    expect(state.steps.first.startsAt, eventsDoors);
    expect(state.options.keys, HostEventPlanOption.values);
  });

  test('no saved plan reads as no plan', () async {
    final container = _container([
      watchEventProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(tonightEvent)),
      watchEventSuccessPlanProvider(
        tonightEvent.id,
      ).overrideWith((ref) => Stream.value(null)),
    ]);
    container.listen(hostEventPlanControllerProvider(eventsRequest), (_, _) {});
    await flushTestEventQueue();
    expect(
      container.read(hostEventPlanControllerProvider(eventsRequest)).status,
      HostEventPlanStatus.noPlan,
    );
  });
}
