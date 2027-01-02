import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation_roster.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_host_app/live/assistance/event_success_presence_summary_provider.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/data/event_assistance_deliveries_repository.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_cases_page.dart';
import 'package:catch_live/domain/event_assistance_deliveries_page.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_presence.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_live/domain/live_plan_step_status.dart';
import 'package:catch_test_support/event_success/event_assistance_cases_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_deliveries_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/live/live_fixtures.dart';

class _Cases extends Fake implements EventAssistanceCasesRepository {
  @override
  Stream<EventAssistanceCasesPage> watchPage(
    EventAssistanceCaseQuery query, {
    required String actorUid,
  }) => Stream.value(
    casesPage(
      rows: [
        caseRow(caseId: 'case:a-late')
          ..['receivedAt'] = 1500
          ..['displayName'] = 'Kabir',
        caseRow(caseId: 'case:b-early')..['displayName'] = 'Aanya',
      ],
    ),
  );
}

class _Deliveries extends Fake implements EventAssistanceDeliveriesRepository {
  @override
  Stream<EventAssistanceDeliveriesPage> watchPage(
    EventAssistanceDeliveryQuery query,
  ) => Stream.value(deliveryPage());
}

final _standings = EventSuccessStandings(
  id: liveEvent.id,
  eventId: liveEvent.id,
  organizerId: liveEvent.organizerId,
  unitOutcome: EventSuccessUnitOutcome.score,
  revision: 4,
  latestRoundIndex: 0,
  rounds: const [],
  entries: [liveStandings[1], liveStandings[0]],
  createdAt: liveDoors,
  updatedAt: liveDoors,
);

ProviderContainer _container({
  EventSuccessPlan? plan,
  bool planRead = true,
  AsyncValue<EventSuccessPresenceSummary>? presence,
}) {
  final container = ProviderContainer.test(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
      watchEventSuccessPlanProvider(liveEvent.id).overrideWith(
        (ref) => planRead ? Stream.value(plan) : const Stream.empty(),
      ),
      watchEventParticipationRosterProvider(liveEvent.id).overrideWith(
        (ref) => Stream.value(
          const EventParticipationRoster(
            bookedIds: [],
            checkedInIds: [],
            waitlistedIds: [],
          ),
        ),
      ),
      watchEventSuccessStandingsProvider(
        liveEvent.id,
      ).overrideWith((ref) => Stream.value(_standings)),
      watchEventSuccessAssignmentsProvider(
        liveEvent.id,
      ).overrideWith((ref) => Stream.value(const [])),
      watchEventAttendeesProvider(
        liveEvent.id,
      ).overrideWith((ref) => Stream.value(const [])),
      eventSuccessPresenceSummaryProvider(
        organizerId: liveEvent.organizerId,
        eventId: liveEvent.id,
        eventStartMillis: liveEvent.startTime.millisecondsSinceEpoch,
      ).overrideWithValue(
        presence ??
            AsyncData(
              EventSuccessPresenceSummary(
                liveControlRevision: 7,
                nextRoundIndex: 1,
                policy: const EventSuccessPresencePolicy(
                  heartbeatIntervalSeconds: 30,
                  presentWindowSeconds: 90,
                  likelyDepartedAfterSeconds: 300,
                ),
                entries: const [],
                lateArrivals: [liveArrival],
              ),
            ),
      ),
      eventAssistanceCasesRepositoryProvider.overrideWithValue(_Cases()),
      eventAssistanceDeliveriesRepositoryProvider.overrideWithValue(
        _Deliveries(),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<HostLiveState> _settle(ProviderContainer container) async {
  final provider = hostLiveControllerProvider(liveEvent);
  container.listen(provider, (_, _) {});
  for (var i = 0; i < 10; i++) {
    await container.pump();
    await flushTestEventQueue(times: 1);
  }
  return container.read(provider);
}

void main() {
  test('the console composes the plan, the room, the needs and the '
      'scoreboard from its listeners', () async {
    final state = await _settle(_container(plan: livePlan()));
    final steps = liveRunOfShow();

    expect(state.status, HostLiveStatus.running);
    expect(state.steps.map((step) => step.step.title), [
      for (final step in steps) step.title,
    ]);
    expect(state.steps.first.startsAt, liveDoors);
    expect(
      state.steps[1].startsAt,
      liveDoors.add(Duration(minutes: steps.first.durationMinutes)),
    );
    expect(state.steps.map((step) => step.status).take(3), [
      LivePlanStepStatus.done,
      LivePlanStepStatus.now,
      LivePlanStepStatus.next,
    ]);
    expect(state.checkedIn, 26);
    expect(state.booked, 30);
    expect(state.places, 30);
    expect(state.scores, isTrue);
    expect(state.standings.map((entry) => entry.unitLabel), [
      'Quizzy Rascals',
      'Harbour Lights',
    ]);
    expect(state.leader, 'Quizzy Rascals');
    expect(state.scoredRounds, 1);
    expect(state.presenceRevision, 7);
    expect(state.needsChecking, isFalse);
    expect(state.needs.map((need) => need.id), [
      'help-case:b-early',
      'help-case:a-late',
      'arrival-guest-rhea',
      'delivery-${deliveryId()}',
    ]);
  });

  test('a needs source still read is checking; one that failed is an error, '
      'not an all-clear', () async {
    final checking = await _settle(
      _container(plan: livePlan(), presence: const AsyncLoading()),
    );
    expect(checking.needsChecking, isTrue);
    expect(checking.needsError, isNull);

    final offline = StateError('offline');
    final failed = await _settle(
      _container(
        plan: livePlan(),
        presence: AsyncError(offline, StackTrace.empty),
      ),
    );
    expect(failed.needsChecking, isFalse);
    expect(failed.needsError, same(offline));
  });

  test('a complete plan is finished with every step done', () async {
    final state = await _settle(
      _container(plan: livePlan(status: EventSuccessPlanStatus.complete)),
    );

    expect(state.status, HostLiveStatus.finished);
    expect(
      state.steps.every((step) => step.status == LivePlanStepStatus.done),
      isTrue,
    );
  });

  test('no saved plan is its own state; an unread plan is loading', () async {
    expect((await _settle(_container())).status, HostLiveStatus.noPlan);
    expect(
      (await _settle(_container(planRead: false))).status,
      HostLiveStatus.loading,
    );
  });

  test('the scores screen enters the round after the last saved one and '
      'offers the unrevealed round', () async {
    final container = _container(plan: livePlan());
    final provider = hostLiveScoresControllerProvider(liveEvent);
    container.listen(provider, (_, _) {});
    for (var i = 0; i < 10; i++) {
      await container.pump();
      await flushTestEventQueue(times: 1);
    }
    final state = container.read(provider);

    expect(state.status, HostLiveScoresStatus.ready);
    expect(state.units.map((unit) => unit.label), [
      'Quizzy Rascals',
      'Harbour Lights',
    ]);
    expect(state.units.first.total, 41);
    expect(state.roundIndex, 1);
    expect(state.standingsRevision, 4);
    expect(state.revealRoundIndex, 0);
    expect(state.countdownSeconds, 10);
  });

  group('court games add up points by player', () {
    EventSuccessAssignment player(
      String uid,
      List<EventSuccessRotationSlot> slots,
    ) => EventSuccessAssignment(
      id: 'event_$uid',
      eventId: liveEvent.id,
      organizerId: liveEvent.organizerId,
      uid: uid,
      moduleId: 'guided_rotations',
      label: 'Rotations',
      displayTitle: 'Rotations',
      peerUids: const [],
      source: 'generated',
      rotationSlots: slots,
      createdAt: liveDoors,
      updatedAt: liveDoors,
    );
    EventSuccessRotationSlot slot(
      int round,
      String peer, {
      List<String> opponents = const [],
      int court = 0,
    }) => EventSuccessRotationSlot(
      roundIndex: round,
      label: 'Round ${round + 1}',
      startsAt: liveDoors,
      endsAt: liveDoors.add(const Duration(minutes: 15)),
      peerUid: peer,
      partnerUid: opponents.isEmpty ? null : peer,
      opponentUids: opponents,
      courtIndex: opponents.isEmpty ? null : court,
      unitIndex: court,
      compatibility: 'social',
    );
    EventAttendee guest(String uid, String name) => EventAttendee(
      id: 'attendee-$uid',
      eventId: liveEvent.id,
      organizerId: liveEvent.organizerId,
      linkedUid: uid,
      displayName: name,
      searchName: name.toLowerCase(),
      source: EventAttendeeSource.hostManual,
      status: EventAttendeeStatus.checkedIn,
      createdAt: liveDoors,
      updatedAt: liveDoors,
    );
    final guests = [
      guest('a', 'Asha'),
      guest('b', 'Bela'),
      guest('c', 'Chirag'),
      guest('d', 'Dev'),
      guest('e', 'Esha'),
    ];
    final plan = livePlan();
    EventSuccessStandings afterRoundOne() => EventSuccessStandings(
      id: liveEvent.id,
      eventId: liveEvent.id,
      organizerId: liveEvent.organizerId,
      unitOutcome: EventSuccessUnitOutcome.score,
      revision: 1,
      latestRoundIndex: 0,
      rounds: const [],
      entries: const [
        EventSuccessStandingEntry(
          unitId: 'player_a',
          unitLabel: 'Asha',
          position: 1,
          value: 11,
          roundsRecorded: 1,
        ),
        EventSuccessStandingEntry(
          unitId: 'player_e',
          unitLabel: 'Esha',
          position: 2,
          value: 7,
          roundsRecorded: 1,
        ),
      ],
      createdAt: liveDoors,
      updatedAt: liveDoors,
    );

    test('a pickleball night has scores, and its players are not teams', () {
      final event = buildEvent(
        eventFormat: EventFormatSnapshot.fromActivityKind(
          ActivityKind.pickleball,
        ),
      );
      final state = hostLiveState(
        event: event,
        plan: plan,
        standings: afterRoundOne(),
      );
      expect(state.scores, isTrue);
      expect(state.scoredRounds, 1);
      expect(state.teams, 0);
    });

    test('both partners take the points of their side', () {
      final state = hostLiveScoresState(
        now: liveEvent.startTime,
        plan: plan.copyWith(publishedRotationRoundIndex: 1),
        standings: afterRoundOne(),
        assignments: const [],
        attendees: guests,
        rotationAssignments: [
          player('a', [
            slot(0, 'e', opponents: ['c', 'd']),
            slot(1, 'b', opponents: ['c', 'd'], court: 1),
          ]),
          player('b', [
            slot(1, 'a', opponents: ['c', 'd'], court: 1),
          ]),
          player('c', [
            slot(1, 'd', opponents: ['a', 'b'], court: 1),
          ]),
          player('d', [
            slot(1, 'c', opponents: ['a', 'b'], court: 1),
          ]),
          player('e', [
            slot(0, 'a', opponents: ['c', 'd']),
          ]),
        ],
      );

      expect(state.roundIndex, 1);
      expect(state.sides.map((side) => side.label), [
        'Asha + Bela',
        'Chirag + Dev',
      ]);
      expect(state.sides.map((side) => side.courtIndex), [1, 1]);
      final saved = state.outcomes({state.sides.first.id: 11});
      expect(saved.map((entry) => (entry.unitId, entry.toJson()['score'])), [
        ('player_a', 11),
        ('player_b', 11),
        ('player_c', 0),
        ('player_d', 0),
      ]);
      // Esha sits this round out and keeps her points and her place.
      expect(state.units.map((unit) => (unit.label, unit.total)).take(2), [
        ('Asha', 11),
        ('Esha', 7),
      ]);
    });

    test('in a one-on-one game each player is a side', () {
      final state = hostLiveScoresState(
        now: liveEvent.startTime,
        plan: plan.copyWith(publishedRotationRoundIndex: 0),
        standings: null,
        assignments: const [],
        attendees: guests,
        rotationAssignments: [
          player('a', [slot(0, 'b')]),
          player('b', [slot(0, 'a')]),
        ],
      );
      expect(state.sides.map((side) => side.label), ['Asha', 'Bela']);
      expect(
        state
            .outcomes({state.sides.last.id: 9})
            .map((entry) => (entry.unitId, entry.toJson()['score'])),
        [('player_a', 0), ('player_b', 9)],
      );
    });

    test('places are always one full order, and partners take their own', () {
      final state = hostLiveScoresState(
        now: liveEvent.startTime,
        outcome: EventSuccessUnitOutcome.rank,
        plan: plan.copyWith(publishedRotationRoundIndex: 0),
        standings: null,
        assignments: const [],
        attendees: guests,
        rotationAssignments: [
          player('a', [
            slot(0, 'b', opponents: ['c', 'd']),
          ]),
          player('b', [
            slot(0, 'a', opponents: ['c', 'd']),
          ]),
          player('c', [
            slot(0, 'd', opponents: ['a', 'b']),
          ]),
          player('d', [
            slot(0, 'c', opponents: ['a', 'b']),
          ]),
        ],
      );
      expect(state.sides.map((side) => side.label), [
        'Asha',
        'Bela',
        'Chirag',
        'Dev',
      ]);
      // Moving Chirag up to first sends Asha to the place Chirag left.
      final entered = state.enter(const {}, 'player_c', 1);
      expect(state.outcomes(entered).map((entry) => entry.toJson()['rank']), [
        3,
        2,
        1,
        4,
      ]);
      expect(state.preview(entered).map((entry) => entry.unitLabel), [
        'Chirag',
        'Bela',
        'Asha',
        'Dev',
      ]);
      expect(state.outcomes(const {}).map((entry) => entry.toJson()['rank']), [
        1,
        2,
        3,
        4,
      ]);
    });

    test('a finish is recorded per group and never sets a leader', () {
      final board = EventSuccessStandings.fromCompletionRounds({
        'id': liveEvent.id,
        'eventId': liveEvent.id,
        'organizerId': liveEvent.organizerId,
        'unitOutcome': 'completion',
        'revision': 2,
        'rounds': [
          {
            'roundIndex': 0,
            'entries': [
              {'unitId': 'easy', 'unitLabel': 'Easy pace', 'completed': false},
              {'unitId': 'fast', 'unitLabel': 'Fast pace', 'completed': true},
            ],
          },
        ],
        'createdAt': liveDoors,
        'updatedAt': liveDoors,
      });
      final state = hostLiveScoresState(
        now: liveEvent.startTime,
        outcome: EventSuccessUnitOutcome.completion,
        plan: plan,
        standings: board,
        assignments: const [],
        attendees: const [],
      );
      expect(state.roundIndex, 1);
      expect(state.standingsRevision, 2);
      expect(
        state
            .outcomes(state.enter(const {}, 'easy', 1))
            .map((entry) => (entry.unitLabel, entry.toJson()['completed'])),
        [('Fast pace', false), ('Easy pace', true)],
      );
      final live = hostLiveState(
        event: buildEvent(
          eventFormat: EventFormatSnapshot.fromActivityKind(
            ActivityKind.socialRun,
          ),
        ),
        plan: plan,
        standings: board,
      );
      expect(live.scores, isTrue);
      expect(live.scoredRounds, 1);
      expect(live.leader, isNull);
    });

    test('once the countdown is over the next round can be shown', () {
      final started = liveEvent.startTime;
      HostLiveScoresState at(Duration after) => hostLiveScoresState(
        now: started.add(after),
        plan: plan.copyWith(
          revealStatus: EventSuccessRevealStatus.countingDown,
          activeRevealRoundIndex: 0,
          revealStartedAt: started,
        ),
        standings: afterRoundOne(),
        assignments: const [],
        attendees: guests,
      );
      expect(at(const Duration(seconds: 3)).countingDown, isTrue);
      final over = at(const Duration(seconds: 11));
      expect(over.countingDown, isFalse);
      // Round one is out, and round two has no scores yet.
      expect(over.revealRoundIndex, isNull);
    });

    test('a round not sent to phones has nothing to enter', () {
      final rotations = [
        player('a', [slot(0, 'b'), slot(1, 'c')]),
      ];
      final before = hostLiveScoresState(
        now: liveEvent.startTime,
        plan: plan,
        standings: null,
        assignments: const [],
        attendees: guests,
        rotationAssignments: rotations,
      );
      expect(before.units, isEmpty);
      expect(before.sides, isEmpty);

      final between = hostLiveScoresState(
        now: liveEvent.startTime,
        plan: plan.copyWith(publishedRotationRoundIndex: 0),
        standings: afterRoundOne(),
        assignments: const [],
        attendees: guests,
        rotationAssignments: rotations,
      );
      expect(between.sides, isEmpty);
      expect(between.standings, hasLength(2));
      expect(between.revealRoundIndex, 0);
    });
  });

  test('a night that moves runs on its own board', () {
    expect(hostLiveConsoleFits(liveEvent), isTrue);
    expect(
      hostLiveConsoleFits(
        buildEvent(
          eventFormat: EventFormatSnapshot.fromActivityKind(
            ActivityKind.socialRun,
          ),
        ),
      ),
      isFalse,
    );
    expect(
      hostLiveConsoleFits(
        buildEvent(
          eventFormat: EventFormatSnapshot.fromActivityKind(
            ActivityKind.pubQuiz,
          ),
          itinerary: const [
            EventItineraryItem(
              id: 'stop-2',
              kind: EventItineraryKind.stop,
              offsetMinutes: 60,
              title: 'Second bar',
              location: EventMeetingLocation(
                name: 'Bar',
                latitude: 19,
                longitude: 72,
              ),
            ),
          ],
        ),
      ),
      isFalse,
    );
  });
}
