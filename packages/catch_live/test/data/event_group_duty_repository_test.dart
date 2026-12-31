import 'package:catch_account/account.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_live/domain/live_tags.dart';
import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/cache/callable_read.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/platform/cache/cache_lifetime_harness.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/event_success/event_assistance_participation_fixtures.dart';

EventGroupDutyRead _read(AuthenticatedSession session, String eventId) =>
    EventGroupDutyRead(
      session: session,
      organizerId: 'org-1',
      eventId: eventId,
    );

class _CountingRepository extends Fake implements EventGroupDutyRepository {
  _CountingRepository(this.backend);
  final FakeCacheBackend backend;

  @override
  Future<EventGroupDuties> read(EventGroupDutyRead read) async => groupDuties(
    eventTitle: await backend.fetch(uid: read.session.uid, id: read.eventId),
  );
}

void main() {
  cacheLifetimeHarness(
    CacheHarnessSubject(
      description: "A staff member's groups",
      policy: CachePolicies.liveOperations,
      readOwner: (session, id) =>
          eventGroupDutyBoardProvider(_read(session, id)),
      overrides: (backend) => [
        eventGroupDutyRepositoryProvider.overrideWithValue(
          _CountingRepository(backend),
        ),
      ],
      tagFor: LiveTags.groupDuties,
      dataOf: (value) =>
          (value! as CachedRead<EventGroupDuties>).data.eventTitle!,
    ),
  );

  test('asks for the event only; the server chooses the groups', () async {
    final functions = ParticipationTestFunctions()
      ..response = groupDutiesWire();
    final container = ProviderContainer.test(
      overrides: [uidProvider.overrideWith((ref) => Stream.value('staff-1'))],
    );
    container.listen(authenticatedSessionProvider, (_, _) {});
    await container.read(uidProvider.future);
    final session = container.read(authenticatedSessionProvider).requireValue;

    final duties = await EventGroupDutyRepository(
      functions,
    ).read(_read(session, 'event-1'));

    expect(functions.calls.single.name, 'getEventGroupDuties');
    expect(functions.calls.single.input, {
      'context': {'mode': 'live', 'organizerId': 'org-1', 'eventId': 'event-1'},
    });
    expect(duties.groups.single.scope, groupDutyScope());
  });
}
