import 'package:catch_consumer_app/companion/companion_schedule_entry.dart';
import 'package:catch_consumer_app/companion/companion_schedule_step.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_test_support/events_test_helpers.dart'
    show buildEvent, buildPublicProfile;
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _start = DateTime(2026, 11, 6, 17);

EventSuccessRotationSlot _doublesSlot(int round) => EventSuccessRotationSlot(
  roundIndex: round,
  label: 'Round ${round + 1}',
  startsAt: _start.add(Duration(minutes: 15 * round)),
  endsAt: _start.add(Duration(minutes: 15 * round + 15)),
  peerUid: 'tara',
  partnerUid: 'tara',
  opponentUids: const ['nikhil', 'zoya'],
  courtIndex: 1,
  peerCount: 3,
  compatibility: 'social',
);

EventSuccessSitOutSlot _bench(int round, {EventSuccessBenchNote? note}) =>
    EventSuccessSitOutSlot(
      roundIndex: round,
      label: 'Round ${round + 1}',
      startsAt: _start.add(Duration(minutes: 15 * round)),
      endsAt: _start.add(Duration(minutes: 15 * round + 15)),
      whySummary: 'Sitting out this round.',
      whyCodes: const ['sit_out'],
      benchNote: note,
    );

EventSuccessAssignment _assignment({
  required List<EventSuccessRotationSlot> slots,
  required List<EventSuccessSitOutSlot> sitOuts,
}) => EventSuccessAssignment(
  id: 'event-1_guided_rotations_me',
  eventId: 'event-1',
  organizerId: 'club-1',
  uid: 'me',
  moduleId: 'guided_rotations',
  label: 'Guided rotations',
  displayTitle: 'Guided rotations',
  peerUids: const ['tara', 'nikhil', 'zoya'],
  source: 'server_v1',
  createdAt: _start,
  updatedAt: _start,
  rotationSlots: slots,
  sitOutSlots: sitOuts,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: Material(child: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  test('the schedule lists doubles bench rounds in round order', () {
    final entries = rotationScheduleEntries(
      _assignment(
        slots: [_doublesSlot(0), _doublesSlot(2)],
        sitOuts: [_bench(1, note: EventSuccessBenchNote.commonArea)],
      ),
    );

    expect(entries.map((entry) => entry.roundIndex), [0, 1, 2]);
    expect(entries[1], isA<RotationScheduleBench>());
  });

  test('a singles break without a bench note stays off the schedule', () {
    final entries = rotationScheduleEntries(
      _assignment(slots: [_doublesSlot(0)], sitOuts: [_bench(1)]),
    );
    expect(entries, hasLength(1));
  });

  testWidgets('a doubles game names the court, the partner and both '
      'opponents', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => CatchTimelineList(
          steps: [
            CompanionScheduleStep.game(
              context.l10n,
              now: DateTime(2026),
              event: buildEvent(),
              slot: _doublesSlot(0),
              profilesByUid: {
                for (final (uid, name) in const [
                  ('tara', 'Tara'),
                  ('nikhil', 'Nikhil'),
                  ('zoya', 'Zoya'),
                ])
                  uid: buildPublicProfile(uid: uid, name: name),
              },
            ),
          ],
        ),
      ),
    );

    expect(find.text('You and Tara'), findsOneWidget);
    expect(
      find.textContaining('Court 2, against Nikhil and Zoya'),
      findsOneWidget,
    );
  });

  testWidgets('a round runs in the time of the event, not of the phone', (
    tester,
  ) async {
    final event = buildEvent().copyWith(eventTimezone: 'America/New_York');
    final startsAt = DateTime.utc(2026, 6, 1, 23);
    await _pump(
      tester,
      Builder(
        builder: (context) => CatchText(
          companionRoundTime(
            context.l10n,
            event,
            round: 'Round 1',
            startsAt: startsAt,
            endsAt: startsAt.add(const Duration(minutes: 20)),
          ),
        ),
      ),
    );

    expect(find.text('Round 1 · 7:00 to 7:20 PM'), findsOneWidget);
  });

  testWidgets('the bench says to mix in the common area', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => CatchTimelineList(
          steps: [
            CompanionScheduleStep.bench(
              context.l10n,
              now: DateTime(2026),
              event: buildEvent(),
              slot: _bench(1, note: EventSuccessBenchNote.commonArea),
            ),
          ],
        ),
      ),
    );

    expect(find.text('You sit this one out'), findsOneWidget);
    expect(find.textContaining('Mingle with the others'), findsOneWidget);
  });

  test('a round is over, on now or still to come', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final slot = _doublesSlot(0);
    CatchSectionStepStatus at(DateTime now) => CompanionScheduleStep.game(
      l10n,
      event: buildEvent(),
      slot: slot,
      profilesByUid: const {},
      now: now,
    ).status;
    const minute = Duration(minutes: 1);
    expect(at(slot.startsAt.subtract(minute)), CatchSectionStepStatus.next);
    expect(at(slot.startsAt), CatchSectionStepStatus.current);
    expect(at(slot.endsAt), CatchSectionStepStatus.done);
  });
}
