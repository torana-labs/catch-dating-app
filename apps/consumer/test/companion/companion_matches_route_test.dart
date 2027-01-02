import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/data/event_contest_send_journal.dart';
import 'package:catch_live/data/event_success_companion_clock.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart'
    show buildEvent, buildEventParticipation, buildUser;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Entries extends Fake implements EventEntryRepository {
  _Entries(this.inTwo);

  /// The guest plays in a second team too.
  final bool inTwo;

  @override
  Future<EventEntryView> view(String eventId, {String? entryId}) async =>
      EventEntryView(
        kind: EventEntryKind.pair,
        holdsPlace: true,
        open: false,
        playing: [
          const EventEntryPlaying(
            entryId: 'lob',
            name: 'Lob Goblins',
            memberNames: ['Asha', 'Ravi'],
          ),
          if (inTwo)
            const EventEntryPlaying(
              entryId: 'ducks',
              name: 'Wobbly Ducks',
              memberNames: ['Asha', 'Noor'],
            ),
        ],
      );
}

class _Contests extends Fake implements EventContestRepository {
  final reported = <List<int>>[];

  /// What the first score sent waits for.
  Completer<void>? first;

  @override
  Stream<EventContestBoard?> watchShownBoard(String eventId) =>
      Stream.value(matchBoard());

  @override
  Future<void> report({
    required String eventId,
    required String contestId,
    required List<String> sideEntryIds,
    required List<int> scores,
  }) async {
    reported.add(scores);
    if (reported.length == 1) await first?.future;
  }
}

Finder _score(int side) => find.descendant(
  of: find.byKey(ValueKey<String>('event-contest-score-$side')),
  matching: find.byType(EditableText),
);

void main() {
  setUpAll(loadCatchTestFonts);

  final event = buildEvent(
    startTime: contestFixtureStart,
    endTime: contestFixtureAt(180),
    eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.pickleball),
  );
  final contests = _Contests();

  Future<void> pump(
    WidgetTester tester, {
    EventProgression? progression,
    bool online = true,
    bool inTwo = false,
    Stream<int>? steps,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final plan = EventSuccessPlan.defaultForEvent(
      event,
      now: contestFixtureStart,
    ).copyWith(status: EventSuccessPlanStatus.live, progression: progression);
    final journal = MemoryCommandJournalStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          watchEventProvider(
            event.id,
          ).overrideWith((ref) => Stream.value(event)),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream.value(buildUser()),
          ),
          watchEventParticipationProvider(event.id, 'runner-1').overrideWith(
            (ref) => Stream.value(
              buildEventParticipation(
                event: event,
                uid: 'runner-1',
                status: EventParticipationStatus.attended,
              ),
            ),
          ),
          watchEventSuccessPlanProvider(event.id).overrideWith((ref) async* {
            yield plan;
            if (steps == null) return;
            yield* steps.map((step) => plan.copyWith(activeStepIndex: step));
          }),
          eventSuccessRepositoryProvider.overrideWithValue(
            EventSuccessRepository(FakeFirebaseFirestore()),
          ),
          appClockProvider.overrideWithValue(
            AppClock.custom(() => contestFixtureNow),
          ),
          eventSuccessCompanionClockProvider.overrideWith(
            (ref) => Stream.value(contestFixtureNow),
          ),
          eventEntryRepositoryProvider.overrideWithValue(_Entries(inTwo)),
          eventContestRepositoryProvider.overrideWithValue(contests),
          isObviouslyOfflineProvider.overrideWith((ref) => !online),
          eventContestSendJournalProvider.overrideWithValue(
            createEventContestSendJournal(
              storage: () async => journal,
              currentAccountId: () => 'runner-1',
            ),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) =>
              CatchRoot(theme: CatchThemeMode.day, child: child!),
          home: EventSuccessCompanionRouteScreen(
            eventId: event.id,
            initialEvent: event,
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  Future<void> sendScore(WidgetTester tester) async {
    await tester.enterText(_score(0), '11');
    await tester.enterText(_score(1), '6');
    await tester.tap(find.byKey(const ValueKey('companion-score-send')));
    await pumpFeatureUi(tester);
  }

  const pools = EventProgression(kind: EventProgressionKind.poolsThenKnockout);

  testWidgets('matches lead the live screen and take a score', (tester) async {
    await pump(tester, progression: pools);
    expect(find.byType(CompanionHeroSection), findsNothing);
    expect(find.text('Court 1'), findsWidgets);
    expect(find.text('Your matches'), findsOneWidget);
    // The pool's table marks the guest's own line.
    expect(find.text('Played'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);

    await sendScore(tester);
    expect(contests.reported, [
      [11, 6],
    ]);
  });

  testWidgets('the host’s next step keeps a score that is half typed', (
    tester,
  ) async {
    final steps = StreamController<int>();
    addTearDown(steps.close);
    await pump(tester, progression: pools, steps: steps.stream);
    await tester.enterText(_score(0), '11');
    for (final step in [1, 2, 3]) {
      steps.add(step);
      await pumpFeatureUi(tester);
      expect(tester.widget<EditableText>(_score(0)).controller.text, '11');
    }
  });

  testWidgets('a second match takes its score while the first is sent', (
    tester,
  ) async {
    contests
      ..reported.clear()
      ..first = Completer<void>();
    addTearDown(() => contests.first = null);
    await pump(tester, progression: pools, inTwo: true);
    await sendScore(tester);
    await tester.tap(find.byKey(const ValueKey('companion-score-confirm')));
    await pumpFeatureUi(tester);
    contests.first!.complete();
    await pumpFeatureUi(tester);
    expect(contests.reported, [
      [11, 6],
      [7, 11],
    ]);
  });

  testWidgets('a score entered offline stays on the phone', (tester) async {
    contests.reported.clear();
    await pump(tester, progression: pools, online: false);
    await sendScore(tester);
    expect(contests.reported, isEmpty);
    expect(find.text('Not sent yet'), findsOneWidget);
    // Ends the timer that tries again.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an event without matches keeps its usual spotlight', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(CompanionHeroSection), findsOneWidget);
    expect(find.text('Your matches'), findsNothing);
  });
}
