import 'dart:async';

import 'package:catch_account/account.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/matches/matches_body.dart';
import 'package:catch_host_app/live/matches/matches_controller.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_host_app/live/matches/widgets/matches_score_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/data/event_contest_send_journal.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'matches_fixtures.dart';

/// What the host's phone asked the server for.
class _Contests extends Fake implements EventContestRepository {
  final calls = <String>[];
  int leftOut = 0;
  String? token;

  /// What the server answers instead of saving; null saves.
  Object? refuses;

  /// The match whose score the server refuses.
  String? refusedScore;

  /// Holds every answer back until it completes.
  Completer<void>? slow;

  @override
  Future<EventContestsSaved> manage(
    String eventId,
    EventContestAction action, {
    EventContest? contest,
    String? entryId,
    List<String>? entryIds,
    String? resourceUnitId,
    DateTime? startsAt,
    bool? withoutAllMarks,
  }) async {
    calls.add(
      [
        action.name,
        ?contest?.id,
        ?entryId,
        ?entryIds?.join(','),
        ?resourceUnitId,
        if (startsAt != null) 'from start',
        if (withoutAllMarks ?? false) 'without all marks',
      ].join(' '),
    );
    await slow?.future;
    if (refuses case final error?) throw error;
    return EventContestsSaved(minutesOver: 0, leftOut: leftOut);
  }

  @override
  Future<void> record({
    required String eventId,
    required String contestId,
    required List<String> sideEntryIds,
    required List<int> scores,
  }) async {
    calls.add('record $contestId ${scores.join('-')}');
    await slow?.future;
    if (contestId == refusedScore) {
      throw const PermissionException('not yours');
    }
  }

  @override
  Future<String?> screenLink(
    String eventId,
    EventScreenLinkAction action,
  ) async {
    calls.add('link ${action.name}');
    return token = switch (action) {
      EventScreenLinkAction.view => token,
      EventScreenLinkAction.turnOn => 'secret',
      EventScreenLinkAction.turnOff => null,
    };
  }
}

class _Clipboard extends Fake implements ClipboardController {
  final copied = <String>[];

  @override
  Future<void> copyText(String text) async => copied.add(text);
}

/// The matches on the live page, which a test can move on.
final _shownMatches = NotifierProvider<_ShownMatches, HostMatchesState>(
  () => throw UnimplementedError(),
);

class _ShownMatches extends Notifier<HostMatchesState> {
  _ShownMatches(this.first);

  final HostMatchesState first;

  @override
  HostMatchesState build() => first;

  void moveOn(HostMatchesState next) => state = next;
}

void main() {
  setUpAll(loadCatchTestFonts);
  late _Contests contests;
  late _Clipboard clipboard;

  setUp(() {
    contests = _Contests();
    clipboard = _Clipboard();
  });

  Future<void> pump(
    WidgetTester tester,
    HostMatchesState matches, {
    Event? event,
    HostLiveState? live,
    HostLiveView view = HostLiveView.now,
    Size size = const Size(393, 2600),
    double textScale = 1,
    bool offline = false,
  }) async {
    final shown = event ?? matchesEvent;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemoryCommandJournalStorage();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => contestsScreen(shown, view: view),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostLiveControllerProvider(
            shown,
          ).overrideWithValue(live ?? contestsLiveState()),
          hostMatchesControllerProvider(
            shown,
          ).overrideWith((ref) => ref.watch(_shownMatches)),
          _shownMatches.overrideWith(() => _ShownMatches(matches)),
          hostLiveNightAlertsProvider(
            shown,
            hostLiveAlertMinute(contestFixtureNow),
          ).overrideWithValue(const HostLiveNightAlerts()),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          isObviouslyOfflineProvider.overrideWith((ref) => offline),
          clipboardControllerProvider.overrideWithValue(clipboard),
          eventContestRepositoryProvider.overrideWithValue(contests),
          eventContestSendJournalProvider.overrideWithValue(
            createEventContestSendJournal(
              storage: () async => storage,
              currentAccountId: () => 'host-1',
            ),
          ),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            ref.watch(uidProvider);
            return child!;
          },
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: CatchRoot(
                theme: CatchThemeMode.day,
                child: CatchNoticeOverlay(child: child!),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    // The sheet or dialog opens, then finishes sliding in.
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 500));
  }

  Finder key(String value) => find.byKey(ValueKey<String>(value));
  final checkScore = find.descendant(
    of: find.byKey(
      const ValueKey<String>('host-matches-need-pool-ducks-thunder'),
    ),
    matching: find.text('Check'),
  );
  Finder dialogButton(String label) =>
      find.descendant(of: find.byType(Dialog), matching: find.text(label));

  testWidgets('a tournament shows its courts in place of the run of show', (
    tester,
  ) async {
    await pump(tester, matchesBoardState());
    expect(find.byType(HostLiveBody), findsNothing);
    expect(find.text('Court 1'), findsWidgets);
    expect(find.text('Standings'), findsOneWidget);
    expect(find.text('Lob Goblins v Two Left Feet'), findsWidgets);
    expect(
      find.ancestor(
        of: find.textContaining('min over'),
        matching: find.byType(CatchBadge),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('calling the next match sends the pair to a free court', (
    tester,
  ) async {
    final state = matchesBoardState();
    await pump(tester, state);
    expect(find.text('Call the next match'), findsOneWidget);
    await tap(tester, find.text('Call the next match'));
    final (:contest, :place) = state.next!;
    expect(contests.calls, ['call ${contest.id} ${place.id}']);
  });

  testWidgets('a score one side sent opens filled in for the host to settle', (
    tester,
  ) async {
    await pump(tester, matchesBoardState());
    await tap(tester, checkScore);
    expect(find.byType(HostMatchesScoreSheet), findsOneWidget);
    await tap(tester, find.text('Confirm score'));
    expect(contests.calls, ['record pool-ducks-thunder 7-11']);
  });

  testWidgets('a no-show asks first, then leaves the draw', (tester) async {
    await pump(tester, matchesBoardState());
    await tap(tester, checkScore);
    await tap(
      tester,
      find.descendant(
        of: key('host-matches-absent-ducks'),
        matching: find.text('No-show'),
      ),
    );
    expect(contests.calls, isEmpty);
    await tap(tester, dialogButton('Mark no-show'));
    expect(contests.calls, ['withdraw ducks']);
  });

  testWidgets('offline, a score waits on the phone and says so', (
    tester,
  ) async {
    await pump(tester, matchesBoardState(), offline: true);
    expect(key('host-matches-offline'), findsOneWidget);
    expect(find.textContaining('min over'), findsNothing);
    await tap(tester, checkScore);
    await tap(tester, find.text('Confirm score'));
    for (var turn = 0; turn < 10; turn++) {
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 10));
    }
    expect(contests.calls, isEmpty);
    expect(
      find.text('Saved on this phone. It sends once you’re online.'),
      findsOneWidget,
    );
  });

  testWidgets('a refused score waits for the host', (tester) async {
    await pump(
      tester,
      matchesBoardState(
        sends: const [
          EventContestUnsent(
            id: 'send-1',
            contestId: 'pool-lob-feet',
            scores: [11, 4],
            refused: true,
          ),
        ],
      ),
    );
    expect(find.textContaining('didn’t go through'), findsOneWidget);
  });

  testWidgets('a draw only the host sees can be shuffled, then shown', (
    tester,
  ) async {
    await pump(
      tester,
      matchesBoardState(board: matchBoard(shown: false, begun: false)),
    );
    await tap(tester, find.text('Shuffle'));
    expect(contests.calls.single, startsWith('draw '));
    expect(contests.calls.single.split(' ')[1].split(','), hasLength(8));
    await tap(tester, find.text('Show guests'));
    expect(contests.calls.last, 'show');
  });

  testWidgets('planning says how many people are not on a team', (
    tester,
  ) async {
    contests.leftOut = 2;
    await pump(tester, matchesBefore(HostMatchesStatus.ready));
    await tap(tester, key('host-matches-dock'));
    expect(contests.calls, ['draw']);
    expect(find.textContaining('2 people aren’t on a team'), findsOneWidget);
  });

  testWidgets('before a draw the board says what is missing', (tester) async {
    for (final (status, title) in const [
      (HostMatchesStatus.nobody, 'Nobody has signed up yet'),
      (HostMatchesStatus.noCourts, 'No courts yet'),
      (HostMatchesStatus.noTeams, 'Make the teams first'),
      (HostMatchesStatus.error, 'The live board didn’t load'),
    ]) {
      await pump(tester, matchesBefore(status));
      expect(find.text(title), findsOneWidget, reason: status.name);
      expect(key('host-matches-dock'), findsNothing, reason: status.name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('what the server refused is said where it was asked for, until '
      'the next try', (tester) async {
    contests.refuses = const NetworkException('unavailable', 'offline');
    await pump(tester, matchesBoardState());
    final failure = find.textContaining('Something went wrong');

    await tap(tester, key('host-matches-dock'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));
    expect(
      find.ancestor(of: failure, matching: find.byType(CatchDock)),
      findsOneWidget,
    );

    // A no-show asked for on the board answers there, and only there.
    await tap(
      tester,
      find.descendant(
        of: key('host-matches-missing-otters'),
        matching: find.text('No-show'),
      ),
    );
    await tap(tester, dialogButton('Mark no-show'));
    expect(
      find.ancestor(
        of: failure,
        matching: find.byType(HostMatchesMissingSection),
      ),
      findsOneWidget,
    );
    // Over the row it is about.
    expect(
      tester.getBottomLeft(failure).dy,
      lessThan(tester.getTopLeft(key('host-matches-missing-otters')).dy),
    );

    contests.refuses = null;
    await tap(tester, key('host-matches-dock'));
    expect(failure, findsNothing);
  });

  testWidgets('why the dock failed goes when the board moves on', (
    tester,
  ) async {
    contests.refuses = const NetworkException('unavailable', 'offline');
    await pump(tester, matchesBoardState());
    final failure = find.textContaining('Something went wrong');
    await tap(tester, key('host-matches-dock'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));
    expect(failure, findsOneWidget);

    ProviderScope.containerOf(tester.element(find.byType(HostLiveScreen)))
        .read(_shownMatches.notifier)
        .moveOn(matchesBoardState(board: matchBoard(shown: false)));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
    expect(find.text('Call the next match'), findsNothing);
    expect(failure, findsNothing);
  });

  testWidgets('of two scores sent at once, a refused first one is still said', (
    tester,
  ) async {
    final done = matchesBoardState().done.take(2).toList();
    contests
      ..slow = Completer<void>()
      ..refusedScore = done.first.id;
    await pump(tester, matchesBoardState());
    for (final contest in done) {
      await tap(tester, key('host-matches-done-${contest.id}'));
      await tap(
        tester,
        find.descendant(
          of: find.byType(HostMatchesScoreSheet),
          matching: find.text('Confirm score'),
        ),
      );
    }
    expect(contests.calls, hasLength(2));
    contests.slow!.complete();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));

    // It names its match, and the board has no failure for the one that went.
    expect(find.byType(CatchNotice), findsOneWidget);
    final notice = tester.widget<CatchNotice>(find.byType(CatchNotice)).notice;
    final first = matchesBoardState().board!;
    expect(
      notice.title,
      contains(first.entry(done.first.sideEntryIds.first)!.name),
    );
    expect(find.byType(CatchLocalizedErrorBanner), findsNothing);
  });

  testWidgets('a score on its way leaves the rest of the board to use', (
    tester,
  ) async {
    contests.slow = Completer<void>();
    final state = matchesBoardState();
    await pump(tester, state);
    await tap(tester, checkScore);
    await tap(tester, find.text('Confirm score'));
    await tap(tester, key('host-matches-dock'));
    expect(contests.calls, [
      'record pool-ducks-thunder 7-11',
      'call ${state.next!.contest.id} ${state.next!.place.id}',
    ]);
    // A second call waits for the first.
    await tester.tapAt(tester.getCenter(key('host-matches-dock')));
    await tester.pump();
    expect(contests.calls, hasLength(2));
    contests.slow!.complete();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
  });

  testWidgets('the rest of a long list is one tap away', (tester) async {
    await pump(tester, matchesBoardState());
    final more = find.text('Show 3 more');
    await tap(tester, more);
    expect(more, findsNothing);
  });

  testWidgets('results wait for a yes that names the missing marks', (
    tester,
  ) async {
    final over = EventContestBoard.fromData({
      ...turnBoardData(),
      'contests': [
        for (final turn
            in turnBoardData()['contests']! as List<Map<String, dynamic>>)
          {...turn, 'status': 'reported'},
      ],
    });
    await pump(tester, turnsBoardState(board: over), event: turnsEvent);
    await tap(tester, key('host-matches-dock'));
    expect(find.textContaining('3 turns have no marks yet'), findsOneWidget);
    await tap(tester, dialogButton('Show the results'));
    expect(contests.calls, ['reveal without all marks']);
  });

  testWidgets('a judged event shares the big screen and the judge page', (
    tester,
  ) async {
    await pump(tester, turnsBoardState(), event: turnsEvent);
    await tap(tester, key('host-matches-links'));
    expect(key('host-matches-screen-copy'), findsNothing);
    await tap(tester, key('host-matches-screen'));
    expect(contests.calls, contains('link turnOn'));
    await tap(tester, key('host-matches-screen-copy'));
    expect(clipboard.copied.single, endsWith('/screen/event-1/secret/'));
    await tap(tester, key('host-matches-judge-copy'));
    expect(clipboard.copied.last, endsWith('/judge/event-1/'));
  });

  testWidgets('a mark says how many marks it comes from', (tester) async {
    await pump(
      tester,
      turnsBoardState(),
      event: turnsEvent,
      view: HostLiveView.scores,
    );
    expect(find.text('8.5 from 1 mark'), findsOneWidget);
    expect(find.text('7.5 from 2 marks'), findsOneWidget);
  });

  for (final (name, size, scale) in const [
    ('a small phone', Size(320, 3200), 1.0),
    ('large text', Size(390, 3600), 1.3),
    ('double text', Size(390, 6000), 2.0),
    ('a tablet', Size(1194, 1400), 1.0),
  ]) {
    testWidgets('everything fits $name', (tester) async {
      for (final view in [HostLiveView.now, HostLiveView.scores]) {
        await pump(
          tester,
          matchesBoardState(),
          view: view,
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await pump(
          tester,
          turnsBoardState(),
          event: turnsEvent,
          view: view,
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  group('hostMatchesState', () {
    test('matches need courts; turns have the stage', () {
      HostMatchesStatus of(EventProgression progression) => hostMatchesState(
        plan: contestsPlan(progression, courts: 0),
        attendees: [checkedInGuest],
      ).status;
      expect(of(matchesProgression), HostMatchesStatus.noCourts);
      expect(of(turnsProgression), HostMatchesStatus.ready);
    });

    test('a mark is the average of what the judges gave', () {
      final state = turnsBoardState();
      expect(state.markOf(state.board!.contests.first), 7.5);
      expect(state.withoutMarks, 0);
    });
  });
}
