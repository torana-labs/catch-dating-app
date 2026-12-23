import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/data/host_requests_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_insights/data/host_attention_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_today_fixtures.dart';

const _uid = 'host-1';
final _request = HostTodayRequest(
  organizerId: 'org-1',
  accountId: _uid,
  now: todayNow,
  cityName: 'Mumbai',
);

HostAttentionProjection _projection(
  List<HostAttentionItem> items, {
  HostAttentionSourceCoverage coverage = HostAttentionSourceCoverage.complete,
}) => HostAttentionProjection(
  organizerId: 'org-1',
  policyVersion: hostAttentionPolicyVersion,
  items: items,
  coverage: hostAttentionCatalogCoverage,
  evaluatedAt: todayNow,
  sourceCoverage: coverage,
);

HostEventRosterInsight _rosterRow(String id, HostRosterInsightSignal signal) =>
    HostEventRosterInsight(
      attendeeId: id,
      contactId: null,
      availability: HostRosterInsightAvailability.ready,
      signals: {signal},
      priorAttendedEventCount: 0,
      priorExpectedEventCount: 0,
      priorNoShowCount: 0,
      lastAttendedAt: null,
      attendanceRate: null,
      catchSpend: const [],
    );

ProviderContainer _container({
  required Stream<List<Event>> events,
  Stream<HostAttentionProjection>? attention,
  Future<HostAttendanceOutboxSummary>? outbox,
  Stream<HostRequests>? requests,
  Future<List<AgentApproval>>? agentApprovals,
}) {
  final container = ProviderContainer.test(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value(_uid)),
      watchActiveEventsForOrganizerProvider(
        _request.eventsQuery,
      ).overrideWith((ref) => events),
      hostAttentionProjectionProvider(
        'org-1',
      ).overrideWith((ref) => attention ?? Stream.value(_projection(const []))),
      hostOrganizerRequestsProvider('org-1').overrideWith(
        (ref) =>
            requests ??
            Stream.value(const HostRequests(rows: [], complete: true)),
      ),
      agentApprovalsProvider.overrideWith(
        (ref, session) => agentApprovals ?? Future.value(const []),
      ),
      hostTodayAttendanceOutboxProvider(_uid).overrideWith(
        (ref) => outbox ?? Future.value(const HostAttendanceOutboxSummary([])),
      ),
      hostAnalyticsRepositoryProvider.overrideWithValue(
        const HostFixtureAnalyticsRepository(),
      ),
      hostAnalyticsDeviceTimezoneProvider.overrideWith(
        (ref) async => 'Asia/Kolkata',
      ),
      hostEventRosterInsightsProvider('tonight').overrideWith(
        (ref) => Stream.value(
          HostEventRosterInsights(
            eventId: 'tonight',
            organizerId: 'org-1',
            cutoffAt: todayNow,
            sourceCoverage: HostRosterInsightCoverage.exact,
            spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
            rows: [
              _rosterRow('r1', HostRosterInsightSignal.firstTime),
              _rosterRow('r2', HostRosterInsightSignal.firstTime),
              _rosterRow('r3', HostRosterInsightSignal.returning),
            ],
            computedAt: todayNow,
          ),
        ),
      ),
    ],
  );
  container.listen(hostTodayControllerProvider(_request), (_, _) {});
  return container;
}

Future<HostTodayState> _settle(ProviderContainer container) async {
  await flushTestEventQueue();
  return container.read(hostTodayControllerProvider(_request));
}

void main() {
  test('what the host\'s agents ask for is work, unread is no all-clear and '
      'a failed read leaves the rest standing', () async {
    final request = AgentApproval(
      id: 'ap_1',
      organizerId: 'org-1',
      agentName: 'Example Agent',
      headline: 'Update to 38 guests of Harbor Night Run',
      lines: const [],
      previewHash: 'hash-1',
      askedAt: todayNow,
      approveBy: todayNow.add(const Duration(days: 1)),
    );
    final asked = (await _settle(
      _container(
        events: Stream.value(const []),
        agentApprovals: Future.value([request, request]),
      ),
    )).needsYou;
    expect(asked.agentApprovals?.headline, request.headline);
    expect(asked.agentApprovals?.count, 2);
    expect(asked.checking, isFalse);

    final unread = (await _settle(
      _container(
        events: Stream.value(const []),
        agentApprovals: Completer<List<AgentApproval>>().future,
      ),
    )).needsYou;
    expect(unread.agentApprovals, isNull);
    expect(unread.checking, isTrue);

    final failed = (await _settle(
      _container(
        events: Stream.value(const []),
        agentApprovals: Future<List<AgentApproval>>.error(StateError('offline'))
          ..ignore(),
      ),
    )).needsYou;
    expect(failed.agentApprovals, isNull);
    expect(failed.checking, isFalse);
    expect(failed.failed, isFalse);
  });

  test('reads loading until the events listener reports', () async {
    final container = _container(events: const Stream.empty());

    expect(
      container.read(hostTodayControllerProvider(_request)).status,
      HostTodayStatus.loading,
    );
  });

  test('a failed events listener is the screen error', () async {
    final container = _container(
      events: Stream.error(StateError('events failed')),
    );

    final state = await _settle(container);
    expect(state.status, HostTodayStatus.error);
    expect(state.error, isA<StateError>());
  });

  test(
    'features the live or next event and lists the rest of the week',
    () async {
      final container = _container(
        events: Stream.value([
          todayEvent('later', start: DateTime(2026, 10, 30, 19)),
          todayEvent('tonight', start: DateTime(2026, 10, 27, 19, 30)),
          todayEvent('over', start: DateTime(2026, 10, 27, 9)),
          todayEvent('far', start: DateTime(2026, 11, 10, 19)),
          todayEvent(
            'cancelled',
            start: DateTime(2026, 10, 28, 19),
            status: EventLifecycleStatus.cancelled,
          ),
        ]),
      );

      final state = await _settle(container);
      expect(state.status, HostTodayStatus.content);
      expect(state.tonight!.event.id, 'tonight');
      expect(state.tonight!.isLive, isFalse);
      expect(state.tonight!.newFaces, 2);
      expect(state.thisWeek.map((event) => event.id), ['later']);
      expect(state.actions, [
        HostTodayAction.openDoor,
        HostTodayAction.messageGuests,
      ]);
    },
  );

  test('an event under way comes first and adds the live console', () async {
    final container = _container(
      events: Stream.value([
        todayEvent('tonight', start: DateTime(2026, 10, 27, 19, 30)),
        todayEvent('now', start: DateTime(2026, 10, 27, 17)),
      ]),
    );

    final state = await _settle(container);
    expect(state.tonight!.event.id, 'now');
    expect(state.tonight!.isLive, isTrue);
    expect(state.actions, contains(HostTodayAction.liveConsole));
  });

  test('nothing within the week is the empty day', () async {
    final container = _container(
      events: Stream.value([
        todayEvent('far', start: DateTime(2026, 11, 10, 19)),
      ]),
    );

    final state = await _settle(container);
    expect(state.status, HostTodayStatus.empty);
    expect(state.tonight, isNull);
    expect(state.thisWeek, isEmpty);
    expect(state.actions, [HostTodayAction.newEvent]);
  });

  test(
    'orders the work by urgency and counts what is due before doors',
    () async {
      final container = _container(
        events: Stream.value([
          todayEvent('tonight', start: DateTime(2026, 10, 27, 19, 30)),
        ]),
        attention: Stream.value(
          _projection([
            todayAttention(
              'later',
              urgency: HostAttentionUrgency.upcoming,
              dueAt: DateTime(2026, 10, 28, 9),
            ),
            todayAttention('now', dueAt: DateTime(2026, 10, 27, 18)),
            todayAttention(
              'soon',
              urgency: HostAttentionUrgency.soon,
              dueAt: DateTime(2026, 10, 27, 19),
            ),
          ]),
        ),
      );

      final state = await _settle(container);
      expect(state.needsYou.items.map((item) => item.id), [
        'now',
        'soon',
        'later',
      ]);
      expect(state.needsYou.dueBeforeDoors, 2);
      expect(state.needsYou.checking, isFalse);
      expect(state.needsYou.failed, isFalse);
    },
  );

  test('an incomplete evaluation is still checking', () async {
    final container = _container(
      events: Stream.value(const <Event>[]),
      attention: Stream.value(
        _projection(const [], coverage: HostAttentionSourceCoverage.overCap),
      ),
    );

    final state = await _settle(container);
    expect(state.needsYou.checking, isTrue);
  });

  test('a failed attention listener fails only Needs you', () async {
    final container = _container(
      events: Stream.value(const <Event>[]),
      attention: Stream.error(StateError('attention failed')),
    );

    final state = await _settle(container);
    expect(state.status, HostTodayStatus.empty);
    expect(state.needsYou.failed, isTrue);
  });

  test('everyone waiting joins Needs you; events no item covers become '
      'groups', () async {
    final container = _container(
      events: Stream.value(const <Event>[]),
      attention: Stream.value(
        _projection([todayAttention('join', dueAt: todayNow)]),
      ),
      requests: Stream.value(
        HostRequests(
          rows: [
            todayRequest('zoya', HostRequestKind.request),
            todayRequest('nikhil', HostRequestKind.waitlist),
            todayRequest(
              'meher',
              HostRequestKind.request,
              eventId: 'run',
              eventName: 'Salt Air Social Run',
            ),
            todayRequest(
              'kabir',
              HostRequestKind.request,
              eventId: 'run',
              eventName: 'Salt Air Social Run',
            ),
          ],
          complete: false,
        ),
      ),
    );

    final needsYou = (await _settle(container)).needsYou;
    expect(needsYou.requests, hasLength(4));
    expect(needsYou.requestsComplete, isFalse);
    expect(
      needsYou.requestGroups.map(
        (group) => (group.focus.eventId, group.focus.kind, group.count),
      ),
      [
        ('tonight', HostRequestKind.waitlist, 1),
        ('run', HostRequestKind.request, 2),
      ],
    );
    expect(
      needsYou.requestFocusOf(needsYou.items.single),
      const HostTodayRequestFocus(
        eventId: 'tonight',
        kind: HostRequestKind.request,
      ),
    );
  });

  test('the requests read still loading is not an all-clear, and its '
      'failure offers the retry', () async {
    final loading = _container(
      events: Stream.value(const <Event>[]),
      requests: const Stream.empty(),
    );
    expect((await _settle(loading)).needsYou.checking, isTrue);

    final failed = _container(
      events: Stream.value(const <Event>[]),
      requests: Stream.error(StateError('requests failed')),
    );
    final state = await _settle(failed);
    expect(state.needsYou.failed, isTrue);
    expect(state.needsYou.checking, isFalse);
  });

  test('device-local attendance writes join the work', () async {
    final container = _container(
      events: Stream.value(const <Event>[]),
      outbox: Future.value(
        HostAttendanceOutboxSummary([
          HostAttendanceOutboxEntry(
            clientOperationId: 'op-1',
            eventId: 'tonight',
            attendeeId: 'a-1',
            desiredCheckedIn: true,
            expectedRevision: 1,
            createdAt: todayNow.subtract(const Duration(hours: 1)),
            status: HostAttendanceOutboxStatus.needsReview,
          ),
        ]),
      ),
    );

    final state = await _settle(container);
    expect(state.needsYou.items.single.kind, HostAttentionKind.attendanceSync);
  });

  test('the thirty-day report gives bookings and ticket sales', () async {
    final container = _container(events: Stream.value(const <Event>[]));

    final state = await _settle(container);
    expect(state.statsPending, isFalse);
    expect(state.lastThirtyDays.map((stat) => stat.kind), [
      HostTodayStatKind.bookings,
      HostTodayStatKind.ticketSales,
    ]);
    expect(state.lastThirtyDays.first.value, 126);
    expect(state.lastThirtyDays.first.previousValue, 107);
    expect(state.lastThirtyDays.last.currencyCode, 'INR');
  });
}
