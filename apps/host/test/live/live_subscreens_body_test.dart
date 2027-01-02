import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_needs_body.dart';
import 'package:catch_host_app/live/live_room_body.dart';
import 'package:catch_host_app/live/live_scores_body.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live/live_fixtures.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  Size size = const Size(390, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        theme: CatchThemeMode.night,
        child: CatchScreen(body: body),
      ),
    ),
  );
  await tester.pump();
}

const _scores = HostLiveScoresState(
  status: HostLiveScoresStatus.ready,
  units: [
    HostLiveScoreUnit(id: 'qr', label: 'Quizzy Rascals', total: 41),
    HostLiveScoreUnit(id: 'hl', label: 'Harbour Lights', total: 38),
  ],
  roundIndex: 1,
  revealRoundIndex: 0,
  countdownSeconds: 10,
);

void main() {
  testWidgets('needs list help, late arrivals and messages together', (
    tester,
  ) async {
    final opened = <HostLiveNeed>[];
    await _pump(
      tester,
      HostLiveNeedsBody(
        needs: [
          HostLiveHelpNeed(liveHelpRequest()),
          HostLiveArrivalNeed(liveArrival),
          HostLiveDeliveryNeed(liveDelivery()),
        ],
        now: liveDoors,
        onOpenNeed: opened.add,
      ),
    );

    // One list: each row says what happened, with no heading over its kind.
    expect(find.byType(HostLiveNeedRow), findsNWidgets(3));
    expect(find.text('Guests asked'), findsNothing);
    expect(find.text('Arrived late'), findsNothing);
    expect(find.text('Dev did not get a message'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(opened.single, isA<HostLiveDeliveryNeed>());
  });

  testWidgets('a guest who found no place says why over their row', (
    tester,
  ) async {
    await _pump(
      tester,
      HostLiveNeedsBody(
        needs: [HostLiveArrivalNeed(liveArrival)],
        now: liveDoors,
        onOpenNeed: (_) {},
        placeErrors: {
          HostLiveArrivalNeed(liveArrival).id: StateError('no place'),
        },
      ),
    );
    final said = find.byType(CatchLocalizedErrorBanner);
    expect(said, findsOneWidget);
    expect(
      tester.getBottomLeft(said).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(HostLiveNeedRow)).dy),
    );
  });

  testWidgets('a round that was not saved says so over Save, and only the '
      'pressed button is busy', (tester) async {
    var saved = 0;
    Widget body({Object? error, bool saving = false}) => HostLiveScoresBody(
      state: _scores,
      entered: const {'hl': 6},
      onEnter: (_, _) {},
      onSave: () => saved++,
      onReveal: () {},
      onRetry: () {},
      saving: saving,
      saveError: error,
    );
    await _pump(tester, body(error: StateError('offline')));
    expect(
      tester.getBottomLeft(find.byType(CatchLocalizedErrorBanner)).dy,
      lessThan(tester.getTopLeft(find.text('Save round 2')).dy),
    );
    // What was entered is still there to save again.
    expect(find.text('6'), findsOneWidget);

    await _pump(tester, body(saving: true));
    CatchButton button(String label) =>
        tester.widget(find.widgetWithText(CatchButton, label));
    expect(
      tester
          .widgetList<CatchButton>(find.byType(CatchButton))
          .where((button) => button.status == CatchButtonStatus.loading)
          .length,
      1,
    );
    expect(button('Reveal to everyone').onPressed, isNotNull);
    await tester.tapAt(
      tester.getCenter(find.widgetWithText(CatchButton, 'Reveal to everyone')),
    );
    expect(saved, 0);
  });

  testWidgets('an empty needs list says so unless a source is checking', (
    tester,
  ) async {
    await _pump(
      tester,
      HostLiveNeedsBody(needs: const [], now: liveDoors, onOpenNeed: (_) {}),
    );
    expect(find.text('Nothing needs you right now.'), findsOneWidget);
  });

  testWidgets('scores enter the next round, preview it and reveal the saved '
      'one', (tester) async {
    final entered = <(String, int)>[];
    var saved = 0;
    var revealed = 0;
    await _pump(
      tester,
      HostLiveScoresBody(
        state: _scores,
        entered: const {'hl': 6},
        onEnter: (id, points) => entered.add((id, points)),
        onSave: () => saved++,
        onReveal: () => revealed++,
        onRetry: () {},
      ),
    );

    expect(find.text('Enter round 2'), findsOneWidget);
    expect(find.text('Round 2'), findsNothing);
    expect(find.text('Enter round 2'), findsOneWidget);
    expect(find.text('41 so far'), findsOneWidget);
    expect(find.text('44'), findsOneWidget);
    expect(
      find.text(
        "A 10-second countdown runs on every guest's phone, then the "
        'scores appear together.',
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-live-scores-qr')),
        matching: findByTooltip('More points for Quizzy Rascals'),
      ),
    );
    await tester.tap(find.text('Save round 2'));
    await tester.tap(find.text('Reveal to everyone'));
    expect(entered, [('qr', 1)]);
    expect(saved, 1);
    expect(revealed, 1);
  });

  testWidgets('a court round takes points per side and previews each '
      "player's total", (tester) async {
    const asha = EventSuccessOutcomeUnit(id: 'player_a', label: 'Asha');
    const bela = EventSuccessOutcomeUnit(id: 'player_b', label: 'Bela');
    const chirag = EventSuccessOutcomeUnit(id: 'player_c', label: 'Chirag');
    await _pump(
      tester,
      HostLiveScoresBody(
        state: const HostLiveScoresState(
          status: HostLiveScoresStatus.ready,
          units: [
            HostLiveScoreUnit(id: 'player_c', label: 'Chirag', total: 7),
            HostLiveScoreUnit(id: 'player_a', label: 'Asha', total: 4),
            HostLiveScoreUnit(id: 'player_b', label: 'Bela'),
          ],
          courtSides: [
            HostLiveScoreSide(
              id: 'ab',
              label: 'Asha + Bela',
              units: [asha, bela],
              courtIndex: 1,
            ),
            HostLiveScoreSide(
              id: 'c',
              label: 'Chirag',
              units: [chirag],
              courtIndex: 1,
            ),
          ],
          roundIndex: 1,
        ),
        entered: const {'ab': 11},
        onEnter: (_, _) {},
        onSave: () {},
        onReveal: () {},
        onRetry: () {},
      ),
    );

    expect(find.text('Asha + Bela'), findsOneWidget);
    expect(find.text('Court 2'), findsNWidgets(2));
    expect(find.text('15'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('1. Asha')).dy,
      lessThan(tester.getTopLeft(find.text('2. Bela')).dy),
    );
    expect(find.text('Save round 2'), findsOneWidget);
  });

  testWidgets('places show each team its place and the order that saves', (
    tester,
  ) async {
    final entered = <(String, int)>[];
    await _pump(
      tester,
      HostLiveScoresBody(
        state: const HostLiveScoresState(
          status: HostLiveScoresStatus.ready,
          outcome: EventSuccessUnitOutcome.rank,
          units: [
            HostLiveScoreUnit(id: 'qr', label: 'Quizzy Rascals', total: 1),
            HostLiveScoreUnit(id: 'hl', label: 'Harbour Lights', total: 2),
          ],
          roundIndex: 1,
        ),
        entered: const {},
        onEnter: (id, place) => entered.add((id, place)),
        onSave: () {},
        onReveal: () {},
        onRetry: () {},
      ),
    );

    expect(find.text('Finishing places'), findsOneWidget);
    expect(find.text('1 so far'), findsNothing);
    expect(findByTooltip('Move Quizzy Rascals up'), findsOneWidget);
    await tester.tap(findByTooltip('Move Harbour Lights up'));
    expect(entered, [('hl', 1)]);
  });

  testWidgets('who finished is a switch per group with nothing to reveal', (
    tester,
  ) async {
    final entered = <(String, int)>[];
    await _pump(
      tester,
      HostLiveScoresBody(
        state: const HostLiveScoresState(
          status: HostLiveScoresStatus.ready,
          outcome: EventSuccessUnitOutcome.completion,
          units: [HostLiveScoreUnit(id: 'easy', label: 'Easy pace')],
        ),
        entered: const {},
        onEnter: (id, value) => entered.add((id, value)),
        onSave: () {},
        onReveal: () {},
        onRetry: () {},
      ),
    );

    await tester.tap(find.byType(CatchToggleInput));
    expect(entered, [('easy', 1)]);
    expect(find.text('Save round 1'), findsOneWidget);
    expect(find.text('Reveal to everyone'), findsNothing);
    expect(find.text('Only your team sees this.'), findsOneWidget);
  });

  testWidgets('between court rounds the standings show and only the reveal '
      'is offered', (tester) async {
    var revealed = 0;
    await _pump(
      tester,
      HostLiveScoresBody(
        state: const HostLiveScoresState(
          status: HostLiveScoresStatus.ready,
          units: [HostLiveScoreUnit(id: 'player_a', label: 'Asha', total: 11)],
          courtSides: [],
          roundIndex: 1,
          revealRoundIndex: 0,
          standings: [
            EventSuccessStandingEntry(
              unitId: 'player_a',
              unitLabel: 'Asha',
              position: 1,
              value: 11,
              roundsRecorded: 1,
            ),
          ],
        ),
        entered: const {},
        onEnter: (_, _) {},
        onSave: () {},
        onReveal: () => revealed++,
        onRetry: () {},
      ),
    );

    expect(find.text('Scores after round 1'), findsOneWidget);
    expect(find.text('1. Asha'), findsOneWidget);
    expect(find.text('Save round 2'), findsNothing);
    await tester.tap(find.text('Reveal to everyone'));
    expect(revealed, 1);
  });

  testWidgets('the room shows seats against places in two columns', (
    tester,
  ) async {
    await _pump(
      tester,
      HostLiveRoomBody(
        state: liveState(
          units: const [
            HostLiveUnit(label: 'Table 1', seated: 4, size: 4),
            HostLiveUnit(label: 'Table 2', seated: 3, size: 4),
          ],
        ),
      ),
      size: const Size(1194, 834),
    );

    expect(find.text('Teams and tables'), findsOneWidget);
    expect(find.text('3 of 4'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Table 1')).dy,
      tester.getTopLeft(find.text('Table 2')).dy,
    );
  });
}
