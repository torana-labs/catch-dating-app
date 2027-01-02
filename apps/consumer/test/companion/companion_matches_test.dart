import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_consumer_app/companion/matches/companion_matches_state.dart';
import 'package:catch_consumer_app/companion/matches/widgets/companion_matches_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CompanionMatchesState guestMatches(
  EventContestBoard board,
  String entryId, {
  List<EventContestUnsent> sends = const [],
  String? also,
}) => CompanionMatchesState(
  status: CompanionMatchesStatus.ready,
  turns: board.hasTurns,
  board: board,
  playing: [
    for (final id in [entryId, ?also])
      EventEntryPlaying(
        entryId: id,
        name: board.entry(id)?.name ?? 'Nobody',
        memberNames: const ['Asha', 'Ravi'],
      ),
  ],
  sends: sends,
);

Widget guestMatchesApp(
  CompanionMatchesState state, {
  bool online = true,
  void Function(EventContest, List<int>)? onSend,
  VoidCallback? onRetry,
  Map<String, Object> failures = const {},
}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (_, child) => CatchRoot(theme: CatchThemeMode.day, child: child!),
  home: Material(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: CompanionMatchesSection(
        state: state,
        now: contestFixtureNow,
        color: CatchSurfaceColor.courts,
        online: online,
        asOf: contestFixtureNow,
        onSend: onSend ?? (_, _) {},
        failures: failures,
        onRetry: onRetry ?? () {},
      ),
    ),
  ),
);

Finder _score(int side) => find.descendant(
  of: find.byKey(ValueKey<String>('event-contest-score-$side')),
  matching: find.byType(EditableText),
);

void main() {
  setUpAll(loadCatchTestFonts);

  // A phone's width, tall enough that every part is on it.
  Future<void> pump(WidgetTester tester, Widget app) {
    tester.view
      ..physicalSize = const Size(390, 1500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(app);
  }

  List<CompanionScoreStep> steps(CompanionMatchesState state) => [
    for (final task in state.tasks(contestFixtureNow)) task.step,
  ];
  EventContestUnsent unsent({bool refused = false}) => EventContestUnsent(
    id: 'send-1',
    contestId: 'pool-lob-feet',
    scores: const [11, 6],
    refused: refused,
  );

  group('what a guest sees first', () {
    test('a match that is on, else the next one', () {
      expect(
        guestMatches(matchBoard(), 'lob').hero,
        isA<CompanionMatchesOnNow>(),
      );
      final next = guestMatches(matchBoard(), 'otters').hero;
      expect((next as CompanionMatchesNext).contest.id, 'pool-otters-biscuits');
    });

    test('someone outside the draw is told so', () {
      expect(
        guestMatches(matchBoard(), 'nobody').hero,
        isA<CompanionMatchesNotPlaying>(),
      );
    });

    test('a turn counts down, then waits, then has a place', () {
      expect(
        guestMatches(turnBoard(), 'harbor').hero,
        isA<CompanionMatchesNext>(),
      );
      expect(
        guestMatches(turnBoard(), 'lantern').hero,
        isA<CompanionMatchesTurnDone>(),
      );
      final place = guestMatches(turnBoard(revealed: true), 'kettle').hero;
      expect((place as CompanionMatchesPlace).placing.place, 2);
    });
  });

  group('the score a match needs', () {
    test('follows who has sent one', () {
      expect(steps(guestMatches(matchBoard(), 'lob')), [
        CompanionScoreStep.enter,
      ]);
      expect(steps(guestMatches(matchBoard(), 'ducks')), [
        CompanionScoreStep.confirm,
      ]);
      expect(steps(guestMatches(matchBoard(), 'thunder')), [
        CompanionScoreStep.sent,
      ]);
    });

    test('a scheduled match takes one once its time has come', () {
      expect(steps(guestMatches(matchBoard(), 'otters')), [
        CompanionScoreStep.enter,
      ]);
      expect(
        guestMatches(matchBoard(), 'otters').tasks(contestFixtureAt(100)),
        isEmpty,
      );
    });

    test('one still on the phone, or refused, comes before the server', () {
      expect(steps(guestMatches(matchBoard(), 'lob', sends: [unsent()])), [
        CompanionScoreStep.unsent,
      ]);
      expect(
        steps(
          guestMatches(matchBoard(), 'lob', sends: [unsent(refused: true)]),
        ),
        [CompanionScoreStep.refused],
      );
    });

    test('a judged turn never asks the guest for one', () {
      expect(steps(guestMatches(turnBoard(), 'compass')), isEmpty);
    });
  });

  testWidgets('sends the score typed, and asks again for a draw', (
    tester,
  ) async {
    final sent = <(String, List<int>)>[];
    await pump(
      tester,
      guestMatchesApp(
        guestMatches(matchBoard(), 'lob'),
        onSend: (contest, scores) => sent.add((contest.id, scores)),
      ),
    );
    Future<void> type(String first, String second) async {
      await tester.enterText(_score(0), first);
      await tester.enterText(_score(1), second);
      final send = find.byKey(const ValueKey('companion-score-send'));
      await tester.tap(send);
      await tester.pump();
    }

    await type('9', '9');
    expect(sent, isEmpty);
    await type('11', '6');
    expect(sent.single.$1, 'pool-lob-feet');
    expect(sent.single.$2, [11, 6]);
  });

  testWidgets('keeps a score half typed when its match is called', (
    tester,
  ) async {
    final waiting = matchBoardData();
    (waiting['contests'] as List).cast<Map<String, dynamic>>().firstWhere(
      (contest) => contest['id'] == 'pool-lob-feet',
    )['status'] = 'scheduled';
    await pump(
      tester,
      guestMatchesApp(guestMatches(EventContestBoard.fromData(waiting), 'lob')),
    );
    await tester.enterText(_score(0), '9');
    await pump(tester, guestMatchesApp(guestMatches(matchBoard(), 'lob')));
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('confirms the score the other side sent', (tester) async {
    List<int>? sent;
    await pump(
      tester,
      guestMatchesApp(
        guestMatches(matchBoard(), 'ducks'),
        onSend: (_, scores) => sent = scores,
      ),
    );
    expect(find.text('Quiet Thunder sent this score.'), findsOneWidget);
    final confirm = find.byKey(const ValueKey('companion-score-confirm'));
    await tester.tap(confirm);
    expect(sent, [7, 11]);
  });

  testWidgets('two scores that failed each say so at their own match', (
    tester,
  ) async {
    final failed = StateError('synthetic');
    await pump(
      tester,
      guestMatchesApp(
        guestMatches(matchBoard(), 'lob', also: 'ducks'),
        failures: {'pool-lob-feet': failed, 'pool-ducks-thunder': failed},
      ),
    );
    expect(find.byType(CompanionScoreTaskSection), findsNWidgets(2));
    expect(find.byType(CatchLocalizedErrorBanner), findsNWidgets(2));
  });

  testWidgets('says when the board may be behind', (tester) async {
    await pump(
      tester,
      guestMatchesApp(guestMatches(matchBoard(), 'lob'), online: false),
    );
    expect(
      find.byKey(const ValueKey('companion-matches-offline')),
      findsOneWidget,
    );
  });

  testWidgets('before the draw is shown, and when it cannot load', (
    tester,
  ) async {
    await pump(
      tester,
      guestMatchesApp(
        const CompanionMatchesState(
          status: CompanionMatchesStatus.notYet,
          turns: true,
        ),
      ),
    );
    expect(find.text('No stage time yet'), findsOneWidget);

    var retried = false;
    await pump(
      tester,
      guestMatchesApp(
        const CompanionMatchesState(
          status: CompanionMatchesStatus.error,
          turns: false,
        ),
        onRetry: () => retried = true,
      ),
    );
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
