import 'package:catch_host_app/live/rehearsal/event_rehearsal_steps_state.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_steps_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EventRehearsalBootstrap rehearsal(Map<String, String> tables) {
    final wire = practiceBootstrap(
      actors: [
        for (final MapEntry(:key, :value) in tables.entries)
          {...practiceActor(), 'actorId': key, 'layoutUnitId': value},
      ],
    );
    final units = tables.values.toSet().toList()..sort();
    wire['allocationReview'] = {
      'revision': 0,
      'unitIds': units,
      'assignments': [
        for (final MapEntry(:key, :value) in tables.entries)
          {'attendeeId': key, 'unitId': value},
      ],
      'proposals': <Object>[],
    };
    return EventRehearsalBootstrap.fromCallableData(wire);
  }

  test('a group change must fit and must move someone', () {
    final full = rehearsal({
      'actor-01': 'table-1',
      'actor-02': 'table-1',
      for (var i = 3; i <= 6; i++) 'actor-0$i': 'table-2',
    });
    bool fits(Set<String> moving, String? unitId) =>
        eventRehearsalGroupFits(full, moving: moving, unitId: unitId);

    expect(fits({'actor-03'}, 'table-1'), isTrue);
    expect(fits({'actor-03', 'actor-04'}, 'table-1'), isTrue);
    expect(fits({'actor-03', 'actor-04', 'actor-05'}, 'table-1'), isFalse);
    expect(fits({'actor-01'}, 'table-2'), isFalse);
    expect(fits({'actor-01'}, 'table-1'), isFalse);
    expect(fits(const {}, 'table-1'), isFalse);
    expect(fits({'actor-01'}, null), isFalse);
  });

  test('only guests with something missing can be asked for it', () {
    final steps = practiceStepsRehearsal();
    expect(
      [for (final actor in eventRehearsalDetailRequests(steps)) actor.actorId],
      ['actor-01'],
    );
    expect(eventRehearsalGroupChoices(steps), hasLength(6));
  });

  test('a request for details closes before the event does', () {
    final session = rehearsal({'actor-01': 'table-1'}).session;
    final end = session.virtualStartedAt!.add(
      Duration(minutes: session.setup.durationMinutes),
    );
    final soon = session.virtualNow.add(const Duration(minutes: 15));
    expect(
      eventRehearsalDetailsDeadline(session),
      soon.isBefore(end) ? soon : end,
    );
  });
}
