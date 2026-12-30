import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/assistance/widgets/event_run_settings_editor.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/live/matches_fixtures.dart';

/// Setting an event up to run on matches or stage turns.
void main() {
  setUpAll(loadCatchTestFonts);
  late EventSuccessHostDraft draft;

  Future<void> pump(WidgetTester tester, {bool enabled = true}) async {
    draft = EventSuccessPlan.defaultForEvent(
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

  Future<void> choose(WidgetTester tester, EventRunStyle style) => tap(
    tester,
    find.byKey(ValueKey<String>('event-run-style-${style.name}')),
  );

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

  testWidgets('nothing changes once the event is locked', (tester) async {
    await pump(tester, enabled: false);
    await choose(tester, EventRunStyle.pools);
    expect(draft.hasContests, isFalse);
  });
}
