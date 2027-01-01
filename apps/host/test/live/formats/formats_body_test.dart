import 'package:catch_host_app/live/formats/formats_courts_body.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_body.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_state.dart';
import 'package:catch_host_app/live/formats/formats_courts_state.dart';
import 'package:catch_host_app/live/formats/formats_crawl_body.dart';
import 'package:catch_host_app/live/formats/formats_crawl_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_body.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_pods_body.dart';
import 'package:catch_host_app/live/formats/formats_pods_state.dart';
import 'package:catch_host_app/live/formats/formats_rules_body.dart';
import 'package:catch_host_app/live/formats/formats_rules_controller.dart';
import 'package:catch_host_app/live/formats/formats_rules_state.dart';
import 'package:catch_host_app/live/formats/widgets/formats_rule_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment_features.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/live/formats_captures.dart';
import '../../support/live/formats_fixtures.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  Size size = const Size(390, 2400),
  CatchThemeMode theme = CatchThemeMode.night,
  Widget? overlay,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        theme: theme,
        // As the screen frames it: wide, the panes scroll on their own.
        child: size.width >= 1024
            ? CatchScreen.fixed(body: body, overlay: overlay)
            : CatchScreen(body: body, overlay: overlay),
      ),
    ),
  );
  await tester.pump();
}

HostFormatsCourtsState _courts({int round = 3}) => hostFormatsCourtsState(
  plan: courtsPlan(round: round),
  assignments: courtsAssignments(),
  drafts: const [],
  attendees: formatsAttendees(courtsEvent),
);

void main() {
  group('court board', () {
    testWidgets('shows the round, the courts, who sits out and Rotate now', (
      tester,
    ) async {
      var rotated = 0;
      await _pump(
        tester,
        HostFormatsCourtsBody(
          state: _courts(),
          now: hostFormatsCourtsNow,
          onRotate: () => rotated++,
          onSetUp: () {},
          onRetry: () {},
        ),
      );
      expect(find.text('Round 4 of 8'), findsOneWidget);
      expect(find.text('Rotate in 9:40'), findsOneWidget);
      // The time is the same on every court, so it stands there once.
      expect(find.textContaining('9:40'), findsOneWidget);
      expect(find.text('Court 1'), findsOneWidget);
      expect(find.text('Court 4'), findsOneWidget);
      expect(find.text('Sitting out'), findsOneWidget);
      expect(find.text('2 this round'), findsOneWidget);
      expect(find.text('Fair so far'), findsOneWidget);
      expect(find.text('Pause'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('formats-courts-rotate')));
      expect(rotated, 1);
    });

    testWidgets('doubles courts read one partnership against the other', (
      tester,
    ) async {
      await _pump(
        tester,
        HostFormatsCourtsBody(
          state: hostFormatsCourtsState(
            plan: courtsPlan(round: 1),
            assignments: doublesCourtsAssignments(),
            drafts: const [],
            attendees: formatsAttendees(courtsEvent),
          ),
          now: hostFormatsCourtsNow,
          onRotate: () {},
          onSetUp: () {},
          onRetry: () {},
        ),
      );
      expect(find.textContaining(' against '), findsNWidgets(2));
      expect(find.textContaining('min on court ·'), findsNWidgets(2));
      expect(find.text('Biggest gap in court time'), findsOneWidget);
    });

    testWidgets('on a tablet the courts sit two by two beside Coming up', (
      tester,
    ) async {
      await _pump(
        tester,
        HostFormatsCourtsBody(
          state: _courts(),
          now: hostFormatsCourtsNow,
          onRotate: () {},
          onSetUp: () {},
          onRetry: () {},
        ),
        size: hostFormatsTabletSize,
      );
      expect(find.text('Rotate in 9:40'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Court 1')).dy,
        tester.getTopLeft(find.text('Court 3')).dy,
      );
      expect(find.text('Coming up'), findsOneWidget);
      expect(find.text('Court 3'), findsOneWidget);
    });

    testWidgets('on the last round Rotate now is off', (tester) async {
      var rotated = 0;
      await _pump(
        tester,
        HostFormatsCourtsBody(
          state: _courts(round: 7),
          now: formatsMorning.add(const Duration(minutes: 90)),
          onRotate: () => rotated++,
          onSetUp: () {},
          onRetry: () {},
        ),
      );
      expect(find.text('Last round'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('formats-courts-rotate')));
      expect(rotated, 0);
    });

    testWidgets('with no rotations it offers the setup', (tester) async {
      var setUp = 0;
      await _pump(
        tester,
        HostFormatsCourtsBody(
          state: const HostFormatsCourtsState(
            status: HostFormatsCourtsStatus.noRotations,
          ),
          now: formatsMorning,
          onRotate: () {},
          onSetUp: () => setUp++,
          onRetry: () {},
        ),
      );
      await tester.tap(find.text('Set up'));
      expect(setUp, 1);
    });
  });

  testWidgets('court setup steps the courts and picks the aim', (tester) async {
    final state = hostFormatsCourtsSetupState(
      plan: courtsPlan(),
      eventMinutes: 120,
      players: 22,
      assignments: courtsAssignments(),
    );
    final drafts = <HostFormatsCourtsDraft>[];
    var rules = 0;
    await _pump(
      tester,
      HostFormatsCourtsSetupBody(
        state: state,
        draft: state.saved,
        onDraft: drafts.add,
        onRules: () => rules++,
        onRetry: () {},
      ),
      theme: CatchThemeMode.day,
    );
    expect(find.text('Keep pairs together'), findsNothing);
    await tester.tap(
      find
          .descendant(
            of: find.byKey(const ValueKey('formats-setup-courts')),
            matching: find.byType(CatchStepperRepeatButton),
          )
          .last,
    );
    await tester.pump();
    expect(drafts.last.courts, 5);
    final closeGames = find.byKey(
      const ValueKey('formats-setup-aim-closeGames'),
    );
    await tester.ensureVisible(closeGames);
    await pumpFeatureUi(tester);
    await tester.tap(closeGames);
    expect(drafts.last.aim, HostFormatsCourtsAim.closeGames);
    final answers = find.byKey(const ValueKey('formats-setup-rules'));
    await tester.ensureVisible(answers);
    await pumpFeatureUi(tester);
    await tester.tap(answers);
    expect(rules, 1);
  });

  testWidgets('court setup previews court time before rotations are made', (
    tester,
  ) async {
    final state = hostFormatsCourtsSetupState(
      plan: courtsPlan(),
      eventMinutes: 120,
      players: 40,
      assignments: const [],
    );
    await _pump(
      tester,
      HostFormatsCourtsSetupBody(
        state: state,
        draft: state.saved.copyWith(courts: 3, minutes: 15),
        onDraft: (_) {},
        onRules: () {},
        onRetry: () {},
      ),
      theme: CatchThemeMode.day,
    );
    final notice = find.byKey(const ValueKey('formats-setup-court-time'));
    expect(notice, findsOneWidget);
    // Singles: 6 play each round, 34 sit out; 48 games over 40 players.
    expect(
      find.descendant(
        of: notice,
        matching: find.text('About 18 min on court each'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: notice,
        matching: find.text('Everyone plays 15 to 30 minutes over 8 rounds.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('team mixing shows the tables, shuffles and switches openers', (
    tester,
  ) async {
    var shuffled = 0;
    final openers = <bool>[];
    await _pump(
      tester,
      HostFormatsMixBody(
        state: hostFormatsMixState(
          event: mixEvent,
          plan: mixPlan(),
          shown: mixAssignments(),
          attendees: formatsAttendees(mixEvent, names: mixNames),
        ),
        onShuffle: () => shuffled++,
        onOpeners: openers.add,
        onRetry: () {},
      ),
    );
    expect(find.text('Mix the teams'), findsOneWidget);
    expect(find.text('Table 2 · Harbour Lights'), findsOneWidget);
    expect(find.textContaining('people at 4 tables.'), findsOneWidget);
    expect(find.text('Keep the team names'), findsNothing);
    await tester.tap(find.text('Shuffle again'));
    expect(shuffled, 1);
    await tester.tap(find.byKey(const ValueKey('formats-mix-openers')));
    expect(openers, [false]);
  });

  testWidgets('the crawl board moves everyone and messages who is missing', (
    tester,
  ) async {
    var moved = 0;
    var messaged = 0;
    await _pump(
      tester,
      HostFormatsCrawlBody(
        state: hostFormatsCrawlState(
          event: crawlEvent,
          host: 'Night Shift Socials',
          attendees: crawlAttendees(),
        ),
        now: crawlNow,
        onMove: () => moved++,
        onMessage: () => messaged++,
        onRetry: () {},
      ),
    );
    expect(find.text('Stop 2 of 4 · here since 8:52 PM'), findsOneWidget);
    expect(find.text('With the crawl: 10 of 12'), findsOneWidget);
    expect(find.text('Group A · Meher'), findsWidgets);
    expect(find.text('Ritu Kapoor'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('formats-crawl-move')));
    expect(moved, 1);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('formats-missing-Ritu Kapoor')),
        matching: find.text('Message'),
      ),
    );
    expect(messaged, 1);
  });

  testWidgets('pace pods put a runner in the smallest pod', (tester) async {
    final placed = <(String, String)>[];
    await _pump(
      tester,
      HostFormatsPodsBody(
        state: podsState,
        onPlace: (runner, pod) => placed.add((runner.name, pod.label)),
        onRules: () {},
        onRetry: () {},
      ),
      theme: CatchThemeMode.day,
    );
    expect(find.textContaining('Around 6:30 a km'), findsOneWidget);
    expect(find.text('Send pods to runners'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('formats-unplaced-attendee-anika')),
        matching: find.text('Add'),
      ),
    );
    expect(placed, [('Anika Rao', 'Steady')]);
    expect(
      const HostFormatsPodsState(status: HostFormatsPodsStatus.ready).smallest,
      isNull,
    );
  });

  testWidgets('grouping lists the rules, adds and opens them', (tester) async {
    var added = 0;
    final opened = <HostFormatsRule>[];
    await _pump(
      tester,
      HostFormatsRulesBody(
        state: hostFormatsRulesState(rulesPreview()),
        onAdd: () => added++,
        onOpen: opened.add,
        onRetry: () {},
      ),
      theme: CatchThemeMode.day,
    );
    expect(find.text('Your level'), findsOneWidget);
    expect(find.textContaining('41 of 48 agreed'), findsOneWidget);
    expect(find.text('Consent'), findsOneWidget);
    await tester.tap(find.text('Add a question'));
    expect(added, 1);
    await tester.tap(find.text('Your level'));
    expect(opened.single.question, 'Your level');
  });

  testWidgets('the rule sheet saves the use and how much it matters', (
    tester,
  ) async {
    final saved = <EventSuccessAssignmentFeatureRule>[];
    await _pump(
      tester,
      const SizedBox.shrink(),
      theme: CatchThemeMode.day,
      overlay: HostFormatsRuleSheet(
        sources: [rulesSource],
        onSave: (rule, _) => saved.add(rule),
        onRemove: () {},
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey('formats-rule-mode-preferDifferent')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('formats-rule-save')));
    expect(saved.single.mode, 'preferDifferent');
    expect(saved.single.weight, 3);
    expect(saved.single.questionId, 'level');
  });

  group('typed answers', () {
    Future<List<List<EventSuccessTypedAnswerGroup>?>> open(
      WidgetTester tester, {
      EventSuccessAssignmentFeatureRule? current,
      List<EventSuccessTypedAnswerGroup>? sorted,
      Map<String, int>? answers,
    }) async {
      final saved = <List<EventSuccessTypedAnswerGroup>?>[];
      await _pump(
        tester,
        const SizedBox.shrink(),
        theme: CatchThemeMode.day,
        overlay: HostFormatsRuleSheet(
          sources: [typedSource],
          current: current,
          coverage: current == null ? null : typedCoverage(answers),
          typedAnswers: sorted,
          onSave: (_, typed) => saved.add(typed),
          onRemove: () {},
        ),
      );
      return saved;
    }

    Future<void> pick(WidgetTester tester, String answer, String label) async {
      final field = find.byKey(ValueKey('formats-typed-$answer'));
      await tester.ensureVisible(field);
      await pumpFeatureUi(tester);
      tester
          .widget<CatchPickerField>(
            find.descendant(of: field, matching: find.byType(CatchPickerField)),
          )
          .onOpen!();
      await pumpFeatureUi(tester);
      await tester.tap(
        find.descendant(
          of: find.byWidgetPredicate((widget) => widget is CatchSelectionSheet),
          matching: find.text(label),
        ),
      );
      await pumpFeatureUi(tester);
    }

    Future<void> save(WidgetTester tester) async {
      final button = find.byKey(const ValueKey('formats-rule-save'));
      await tester.ensureVisible(button);
      await pumpFeatureUi(tester);
      await tester.tap(button);
    }

    testWidgets('sort into an option or a group of their own', (tester) async {
      final saved = await open(
        tester,
        current: typedRule(),
        sorted: const [],
        answers: {'north clg': 2, 'Lakeside': 1},
      );
      expect(find.text('2 guests'), findsOneWidget);
      await pick(tester, 'north clg', 'North College');
      await pick(tester, 'Lakeside', 'New group');
      await save(tester);

      final [north, lakeside] = saved.single!;
      expect((north.groupId, north.label), ('north', 'North College'));
      expect(north.answers, ['north clg']);
      // Guests can see the id, so it says nothing about the answer.
      expect((lakeside.groupId, lakeside.label), ('typed_1', 'Lakeside'));
    });

    testWidgets('sorted answers stay sorted, and can be taken back', (
      tester,
    ) async {
      const group = EventSuccessTypedAnswerGroup(
        groupId: 'typed_1',
        label: 'Lakeside',
        answers: ['Lakeside', 'lake side'],
      );
      final saved = await open(
        tester,
        current: typedRule(),
        sorted: const [group],
        answers: {},
      );
      await save(tester);
      expect(saved.single!.single.toJson(), group.toJson());

      await pick(tester, 'lake side', 'Not sorted');
      await save(tester);
      expect(saved.last!.single.answers, ['Lakeside']);
    });

    testWidgets('are hidden from a host who may not read answers', (
      tester,
    ) async {
      final saved = await open(tester, current: typedRule());
      expect(
        find.textContaining('3 guests typed answers that aren’t sorted yet.'),
        findsOneWidget,
      );
      expect(find.text('What guests typed'), findsNothing);
      // Saving the rule leaves the sorting they can't see alone.
      await save(tester);
      expect(saved, [null]);
    });

    testWidgets('come after a new rule is saved', (tester) async {
      await open(tester);
      expect(
        find.textContaining('Guests can type their own answer here.'),
        findsOneWidget,
      );
    });
  });
}
