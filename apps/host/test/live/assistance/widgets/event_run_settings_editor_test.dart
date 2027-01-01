import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/assistance/widgets/event_run_settings_editor.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../matches_fixtures.dart';

/// Setting an event up to run on matches or stage turns.
void main() {
  setUpAll(loadCatchTestFonts);
  late EventSuccessHostDraft draft;

  Future<void> pump(
    WidgetTester tester, {
    bool enabled = true,
    EventSuccessHostDraft? starting,
  }) async {
    draft =
        starting ??
        EventSuccessPlan.defaultForEvent(
          matchesEvent,
          now: contestFixtureStart,
        ).hostDraft;
    tester.view.physicalSize = const Size(320, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => EventRunSettingsEditor(
                  draft: draft,
                  formatOutcome: EventSuccessUnitOutcome.score,
                  enabled: enabled,
                  onChanged: (change) => setState(() => draft = change(draft)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  /// Opens the list and picks [style] by its name.
  Future<void> choose(WidgetTester tester, EventRunStyle style) async {
    await tap(tester, find.byKey(const ValueKey('event-run-style')));
    await pumpFeatureUi(tester);
    await tap(
      tester,
      find.text(switch (style) {
        EventRunStyle.usual => 'The usual way',
        EventRunStyle.pools => 'Pools',
        EventRunStyle.knockout => 'Knockout',
        EventRunStyle.poolsThenKnockout => 'Pools, then a knockout',
        EventRunStyle.turns => 'Turns on a stage',
      }).last,
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('each kind shows only the settings it uses', (tester) async {
    await pump(tester);
    expect(find.byType(CatchStepper), findsNothing);

    await choose(tester, EventRunStyle.poolsThenKnockout);
    expect(draft.progression?.kind, EventProgressionKind.poolsThenKnockout);
    expect(draft.result?.kind, EventResultKind.match);
    expect(find.text('In each pool'), findsOneWidget);
    expect(find.text('Go through from each pool'), findsOneWidget);
    expect(find.text('Play for third place'), findsOneWidget);
    expect(find.text('Judges give marks'), findsNothing);

    await choose(tester, EventRunStyle.turns);
    expect(draft.result?.kind, EventResultKind.judged);
    expect(find.text('In each pool'), findsNothing);
    expect(find.text('Highest mark'), findsOneWidget);

    await tap(
      tester,
      find.descendant(
        of: find.ancestor(
          of: find.text('Judges give marks'),
          matching: find.byType(CatchIndexRow),
        ),
        matching: find.byType(CatchToggleInput),
      ),
    );
    expect(draft.result?.kind, EventResultKind.none);
    expect(find.text('Highest mark'), findsNothing);

    await choose(tester, EventRunStyle.usual);
    expect(draft.hasContests, isFalse);
    expect(draft.result?.kind, EventResultKind.points);
    expect(find.byType(CatchStepper), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a smaller pool never sends everyone through', (tester) async {
    await pump(tester);
    await choose(tester, EventRunStyle.poolsThenKnockout);
    await tap(
      tester,
      find.bySemanticsLabel('Higher: Go through from each pool'),
    );
    expect(draft.progression?.advancePerPool, 3);
    await tap(tester, find.bySemanticsLabel('Lower: In each pool'));
    expect(draft.progression?.poolSize, 3);
    expect(draft.progression?.advancePerPool, 2);
  });

  testWidgets('starting from a preset fills in values the host can change', (
    tester,
  ) async {
    await pump(tester);
    await tap(
      tester,
      find.byKey(const ValueKey('event-run-preset-tournament')),
    );
    expect(draft.progression?.kind, EventProgressionKind.poolsThenKnockout);
    expect(draft.result?.kind, EventResultKind.match);
    expect(draft.entry, EventEntrySettings.together(2));
    final courts = draft.structureConfig.resourceCapacity!.concurrentUnits!;
    await tap(tester, find.bySemanticsLabel('Higher: Courts'));
    expect(draft.structureConfig.resourceCapacity?.concurrentUnits, courts + 1);

    await tap(tester, find.byKey(const ValueKey('event-run-preset-hackathon')));
    expect(draft.progression?.kind, EventProgressionKind.turns);
    expect(draft.result?.kind, EventResultKind.judged);
    expect(find.text('Courts'), findsNothing);
    await tap(tester, find.bySemanticsLabel('Higher: In each team'));
    expect(draft.entry, EventEntrySettings.together(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing changes once the event is locked', (tester) async {
    await pump(tester, enabled: false);
    expect(find.text('Start from'), findsNothing);
    await choose(tester, EventRunStyle.pools);
    expect(draft.hasContests, isFalse);
  });

  testWidgets('friends can sign up together only while groups stay put', (
    tester,
  ) async {
    final base = EventSuccessHostDraft.fromFormat(
      EventFormatSnapshot.fromActivityKind(ActivityKind.openActivity),
      targetAttendeeCount: 20,
    ).copyWith(selectedModuleIds: {EventSuccessModuleCatalog.microPods.id});
    EventSuccessHostDraft teams({int? rounds}) => base.copyWith(
      structureConfig: base.structureConfig.copyWith(
        unitKind: EventSuccessUnitKind.teams,
        unitSize: 4,
        rotationIntervalMinutes: rounds,
      ),
    );
    final together = find.byKey(const ValueKey('event-sign-up-together'));

    await pump(tester, starting: teams());
    await tap(
      tester,
      find.descendant(of: together, matching: find.byType(CatchToggleInput)),
    );
    expect(draft.entry.maxMembers, 4);

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, starting: teams(rounds: 15));
    expect(together, findsNothing);
  });
}
