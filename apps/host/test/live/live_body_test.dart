import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/live_step_dock.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live/live_fixtures.dart';

class _Calls {
  final needs = <HostLiveNeed>[];
  int next = 0;
  int back = 0;
  int finish = 0;
  int allNeeds = 0;
  int scores = 0;
  int message = 0;
  int retry = 0;
}

Future<_Calls> _pump(
  WidgetTester tester,
  HostLiveState state, {
  required DateTime now,
  Size size = const Size(390, 2200),
  HostLiveStepPress? working,
  Object? stepError,
  Map<String, Object> placeErrors = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  final expanded = size.width >= 1024;
  final body = HostLiveBody(
    state: state,
    now: now,
    placeErrors: placeErrors,
    onOpenNeed: calls.needs.add,
    onAllNeeds: () => calls.allNeeds++,
    onEnterScores: () => calls.scores++,
    onMessage: () => calls.message++,
    onRetry: () => calls.retry++,
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        theme: CatchThemeMode.night,
        // As the screen frames it: wide, the panes scroll on their own.
        child: expanded
            ? CatchScreen.fixed(body: body)
            : CatchScreen(
                body: body,
                dock: HostLiveStepDock.shownFor(state)
                    ? HostLiveStepDock(
                        lookupAppLocalizations(const Locale('en')),
                        state: state,
                        working: working,
                        error: stepError,
                        onNext: () => calls.next++,
                        onBack: () => calls.back++,
                        onFinish: () => calls.finish++,
                      )
                    : null,
              ),
      ),
    ),
  );
  await tester.pump();
  return calls;
}

void main() {
  final steps = liveRunOfShow();

  testWidgets('running shows the step, its actions, the room, the needs and '
      'the plan in board order', (tester) async {
    final second = livePlanSteps(1)[1];
    final now = second.startsAt.add(const Duration(minutes: 3, seconds: 20));
    final calls = await _pump(tester, liveState(), now: now);
    final left = second.endsAt.difference(now);

    expect(find.text('Step 2 of ${steps.length} · now'), findsOneWidget);
    expect(
      find.text(
        '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'
        ' left',
      ),
      findsOneWidget,
    );
    expect(find.text(steps[1].hostInstruction), findsOneWidget);
    expect(find.text(steps[1].attendeeExperience), findsOneWidget);
    expect(find.text('Here'), findsOneWidget);
    expect(find.text('26'), findsOneWidget);
    expect(find.text('of 30 booked'), findsOneWidget);
    expect(find.text('Not here yet'), findsOneWidget);
    expect(find.text('Teams'), findsOneWidget);
    expect(find.text('Quizzy Rascals lead'), findsOneWidget);
    expect(find.text('Aanya asked for help'), findsOneWidget);
    expect(find.text('Rhea arrived late'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Done: ${steps[0].title}')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Now: ${steps[1].title}')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Next: ${steps[2].title},')),
      findsOneWidget,
    );

    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(
      top(find.text('Step 2 of ${steps.length} · now')),
      lessThan(top(find.text('Here'))),
    );
    // The way on stands at the foot of the page, under a thumb.
    expect(
      top(find.text('Message everyone here')),
      lessThan(top(find.text('Back a step'))),
    );
    expect(top(find.text('Here')), lessThan(top(find.text('Needs you now'))));
    expect(
      top(find.text('Needs you now')),
      lessThan(top(find.text('The plan'))),
    );

    await tester.tap(find.text('Next: ${steps[2].title}'));
    await tester.tap(find.text('Back a step'));
    await tester.tap(find.text('Help'));
    await tester.tap(find.text('Place'));
    await tester.ensureVisible(find.text('Message everyone here'));
    await tester.tap(find.text('Message everyone here'));
    expect(calls.next, 1);
    expect(calls.back, 1);
    expect(calls.needs.map((need) => need.id), [
      'help-case:one',
      'arrival-guest-rhea',
    ]);
    expect(calls.message, 1);
  });

  testWidgets('the pressed step button says it is working, and both wait', (
    tester,
  ) async {
    final now = liveDoors.add(const Duration(minutes: 40));
    final calls = await _pump(
      tester,
      liveState(),
      now: now,
      working: HostLiveStepPress.back,
    );

    CatchButtonStatus statusOf(String label) => tester
        .widget<CatchButton>(find.widgetWithText(CatchButton, label))
        .status;
    final next = 'Next: ${steps[2].title}';
    expect(statusOf('Back a step'), CatchButtonStatus.loading);
    expect(statusOf(next), CatchButtonStatus.idle);
    await tester.tapAt(tester.getCenter(find.text(next)));
    expect(calls.next, 0);
  });

  testWidgets('a step or a late arrival that failed says so over what was '
      'pressed', (tester) async {
    final arrival = HostLiveArrivalNeed(liveArrival);
    await _pump(
      tester,
      liveState(needs: [HostLiveHelpNeed(liveHelpRequest()), arrival]),
      now: liveDoors.add(const Duration(minutes: 40)),
      stepError: StateError('no step'),
      placeErrors: {arrival.id: StateError('no place')},
    );

    final failures = find.byType(CatchLocalizedErrorBanner);
    expect(failures, findsNWidgets(2));
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final tops = [
      for (final failure in failures.evaluate())
        top(find.byWidget(failure.widget)),
    ]..sort();
    expect(tops.last, lessThan(top(find.text('Back a step'))));
    expect(tops.last, greaterThan(top(find.text('Message everyone here'))));
    expect(tops.first, greaterThan(top(find.text('Aanya asked for help'))));
    expect(tops.first, lessThan(top(find.text('Rhea arrived late'))));
  });

  testWidgets('before doors the first step waits for its start time', (
    tester,
  ) async {
    await _pump(
      tester,
      liveState(activeIndex: 0),
      now: liveDoors.subtract(const Duration(minutes: 20)),
    );

    expect(find.text('Step 1 of ${steps.length} · up first'), findsOneWidget);
    expect(find.text('Starts 7:30 PM'), findsOneWidget);
    expect(find.text('Back a step'), findsNothing);
    expect(find.text('Next: ${steps[1].title}'), findsOneWidget);
  });

  testWidgets('the last step finishes the night', (tester) async {
    final last = steps.length - 1;
    final calls = await _pump(
      tester,
      liveState(activeIndex: last),
      now: livePlanSteps(last)[last].endsAt.add(const Duration(minutes: 2)),
    );

    expect(find.text('2:00 over'), findsOneWidget);
    await tester.tap(find.text('Finish the event'));
    expect(calls.finish, 1);
    expect(calls.next, 0);
  });

  testWidgets('a finished night has no step actions and every step done', (
    tester,
  ) async {
    await _pump(
      tester,
      liveState(activeIndex: steps.length - 1, status: HostLiveStatus.finished),
      now: liveDoors.add(const Duration(hours: 3)),
    );

    expect(find.text('The event is done'), findsOneWidget);
    expect(find.text('All ${steps.length} steps done'), findsOneWidget);
    expect(find.text('Finish the event'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('^Done: ')),
      findsNWidgets(steps.length),
    );
  });

  testWidgets('more needs than fit open the full list', (tester) async {
    final calls = await _pump(
      tester,
      liveState(
        needs: [
          HostLiveHelpNeed(liveHelpRequest()),
          HostLiveArrivalNeed(liveArrival),
          HostLiveDeliveryNeed(liveDelivery()),
        ],
      ),
      now: liveDoors.add(const Duration(minutes: 40)),
    );

    expect(find.text('Dev didn’t get a message'), findsNothing);
    await tester.tap(find.text('All 3'));
    expect(calls.allNeeds, 1);
  });

  testWidgets('no saved plan offers messages and no step', (tester) async {
    final calls = await _pump(
      tester,
      const HostLiveState(status: HostLiveStatus.noPlan),
      now: liveDoors,
    );

    expect(find.text('No plan yet'), findsOneWidget);
    expect(find.text('Back a step'), findsNothing);
    await tester.tap(find.text('Message everyone here'));
    expect(calls.message, 1);
  });

  testWidgets('a failed read offers a retry', (tester) async {
    final calls = await _pump(
      tester,
      const HostLiveState(status: HostLiveStatus.error),
      now: liveDoors,
    );

    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);
  });

  testWidgets('a needs read that failed says so and offers a retry', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostLiveState(
        status: HostLiveStatus.running,
        steps: livePlanSteps(1),
        activeIndex: 1,
        needsError: StateError('offline'),
      ),
      now: liveDoors,
    );

    expect(find.byKey(const ValueKey('host-live-needs-error')), findsOneWidget);
    expect(find.text('Nothing needs you right now.'), findsNothing);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);
  });

  testWidgets('a landscape tablet splits the stage from the side pane', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      liveState(units: const [HostLiveUnit(label: 'Table 1', seated: 4)]),
      now: liveDoors.add(const Duration(minutes: 40)),
      size: const Size(1194, 834),
    );

    expect(find.text('Scores after round 1'), findsOneWidget);
    expect(find.text('1. Quizzy Rascals'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Scores after round 1')).dx,
      lessThan(tester.getTopLeft(find.text('Needs you now')).dx),
    );

    await tester.ensureVisible(find.text('Enter round 2'));
    await tester.pump();
    await tester.tap(find.text('Enter round 2'));
    expect(calls.scores, 1);
  });
}
