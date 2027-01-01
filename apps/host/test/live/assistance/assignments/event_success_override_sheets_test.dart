import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_sheet.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/live/formats_fixtures.dart';

/// Changing groups and pairs by hand: a guest is moved, never typed in twice.
void main() {
  const peer = EventSuccessCompanionFixtures.peerUid;

  Future<void> pump(WidgetTester tester, Widget sheet) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCatchBottomSheet<void>(
                context: context,
                builder: (_) => sheet,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await pumpFeatureUi(tester);
  }

  testWidgets('a guest moves to a new group and leaves the old one', (
    tester,
  ) async {
    List<EventSuccessGroupOverrideRound>? saved;
    await pump(
      tester,
      EventSuccessGroupOverrideSheet(
        assignments: [EventSuccessCompanionFixtures.microPodAssignment],
        participantProfiles: EventSuccessCompanionFixtures.peers,
        onOverride: (rounds) async => saved = rounds,
      ),
    );
    await tap(tester, find.byKey(const ValueKey('overrides.addGroup.0')));
    await tap(tester, find.text('Save your changes'));
    expect(saved, isNull, reason: 'The new group has nobody in it.');
    expect(find.byType(EventSuccessGroupOverrideSheet), findsOneWidget);

    await tap(tester, find.byKey(const ValueKey('overrides.guest.$peer')));
    await tap(tester, find.widgetWithText(CatchMenuRow<int>, 'Group 2'));
    await tap(tester, find.text('Save your changes'));
    final [first, other] = saved!.single.groups;
    expect(first.participantUids, isNot(contains(peer)));
    expect(other.label, 'Group 2');
    expect(other.participantUids, [peer]);
    expect(find.byType(EventSuccessGroupOverrideSheet), findsNothing);
  });

  testWidgets('a new partner leaves the old one without', (tester) async {
    List<EventSuccessRotationOverrideRound>? saved;
    await pump(
      tester,
      EventSuccessRotationOverrideSheet(
        assignments: courtsAssignments(rounds: 1),
        participantProfiles: const [],
        onOverride: (rounds) async => saved = rounds,
      ),
    );
    // The round starts as 2 with 3, 4 with 5, 6 with 7 and 8 with 9.
    await tap(
      tester,
      find.byKey(ValueKey('overrides.pair.0.${formatsUid(2)}')),
    );
    await tap(tester, find.byKey(ValueKey<Object?>(formatsUid(4))));
    await tap(tester, find.text('Save your changes'));
    final pairs = [
      for (final pair in saved!.single.pairings) {pair.uidA, pair.uidB},
    ];
    expect(pairs, hasLength(3));
    // The place in the list is the court, so the new pair stays on the first.
    expect(pairs, [
      {formatsUid(2), formatsUid(4)},
      {formatsUid(6), formatsUid(7)},
      {formatsUid(8), formatsUid(9)},
    ]);
    final paired = {for (final pair in pairs) ...pair};
    expect(paired, isNot(contains(formatsUid(3))));
    expect(paired, isNot(contains(formatsUid(5))));
  });

  testWidgets('a failed save says so in the sheet and keeps the change', (
    tester,
  ) async {
    await pump(
      tester,
      EventSuccessGroupOverrideSheet(
        assignments: [EventSuccessCompanionFixtures.microPodAssignment],
        participantProfiles: EventSuccessCompanionFixtures.peers,
        onOverride: (_) async => throw StateError('no'),
      ),
    );
    await tap(tester, find.text('Save your changes'));
    expect(find.byType(EventSuccessGroupOverrideSheet), findsOneWidget);
    expect(tester.widget<CatchSheet>(find.byType(CatchSheet)).error, isNotNull);
  });
}
