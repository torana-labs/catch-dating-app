import 'package:catch_dating_app/contexts/live/domain/event_assistance_departure_draft.dart';
import 'package:catch_dating_app/event_success/presentation/event_assistance_departure_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadCatchTestFonts);
  for (final record in [false, true]) {
    testWidgets(
      'omitted and explicitly empty rosters stay different: record=$record',
      (tester) async {
        EventAssistanceDepartureDraft? saved;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CatchSheet(
                title: 'Departure',
                mode: CatchSheetMode.scrollable,
                child: EventAssistanceDepartureSection(
                  reviewIdentity: Object(),
                  destinations: const [
                    (target: departureStop, label: 'Next stop', detail: ''),
                    (
                      target: departureMeeting,
                      label: 'Meeting point',
                      detail: '',
                    ),
                  ],
                  guests: const [],
                  canConfirm: true,
                  actorUid: 'host-1',
                  serverTime: departureNow,
                  checkpointUntil: departureNow + 7200000,
                  phase: EventAssistanceDeparturePhase.ready,
                  onConfirm: (draft) => saved = draft,
                  onRetry: () {},
                  onReload: () {},
                  onDone: () {},
                ),
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await pumpFeatureUi(tester);
        }

        expect(find.text('Request a checkpoint report'), findsNothing);
        await tap(find.text('Where are you heading?'));
        await tap(find.text('Next stop'));
        if (record) {
          await tap(find.byKey(const ValueKey('departure.recordRoster')));
          expect(
            find.text('An empty selection records that nobody left with you.'),
            findsOneWidget,
          );
          await tap(find.byKey(const ValueKey('departure.requestCheckpoint')));
        }
        expect(saved, isNull);
        await tap(find.text('Confirm departure'));
        expect(saved!.roster?.attendeeIds, record ? isEmpty : isNull);
        expect(saved!.checkpoint != null, record);
        // Moving back to a fixed location clears the dependent checkpoint choice.
        await tap(find.text('Where are you heading?'));
        await tap(find.text('Meeting point'));
        expect(find.text('Request a checkpoint report'), findsNothing);
        await tap(find.text('Confirm departure'));
        expect(saved!.destination, departureMeeting);
        expect(saved!.checkpoint, isNull);
        expect(saved!.roster?.attendeeIds, record ? isEmpty : isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }

  Future<void> pumpRoute(
    WidgetTester tester, {
    required ValueChanged<String>? onChangeRoute,
    List<EventAssistanceRouteOption> choices = const [],
    bool routeChanging = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CatchSheet(
            title: 'Departure',
            mode: CatchSheetMode.scrollable,
            child: EventAssistanceDepartureSection(
              reviewIdentity: Object(),
              destinations: const [
                (target: departureStop, label: 'Next stop', detail: ''),
                (target: departureMeeting, label: 'Meeting point', detail: ''),
              ],
              currentDestination: 'Next stop',
              guests: const [],
              canConfirm: true,
              actorUid: 'host-1',
              serverTime: departureNow,
              checkpointUntil: departureNow + 7200000,
              phase: EventAssistanceDeparturePhase.ready,
              routeChoices: choices,
              onChangeRoute: onChangeRoute,
              routeChanging: routeChanging,
              onConfirm: (_) {},
              onRetry: () {},
              onReload: () {},
              onDone: () {},
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('the event lead changes a departed group to another route', (
    tester,
  ) async {
    final changed = <String>[];
    await pumpRoute(
      tester,
      onChangeRoute: changed.add,
      choices: [(alternativeId: departureAlternative, label: 'Meeting point')],
    );
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await pumpFeatureUi(tester);
    }

    final button = find.byKey(const ValueKey('departure.changeRoute'));
    expect(tester.widget<CatchButton>(button).onPressed, isNull);
    await tap(
      find.descendant(
        of: find.byKey(const ValueKey('departure.route')),
        matching: find.byIcon(CatchIcons.expand),
      ),
    );
    await tester.tap(
      find
          .descendant(
            of: find.byWidgetPredicate(
              (widget) => widget is CatchMenu<Object?>,
            ),
            matching: find.text('Meeting point'),
          )
          .hitTestable(),
    );
    await pumpFeatureUi(tester);
    await tap(button);
    expect(changed, [departureAlternative]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no route control without alternatives or the lead', (
    tester,
  ) async {
    await pumpRoute(tester, onChangeRoute: (_) {});
    expect(find.byKey(const ValueKey('departure.route')), findsNothing);
    await pumpRoute(
      tester,
      onChangeRoute: null,
      choices: [(alternativeId: departureAlternative, label: 'Meeting point')],
    );
    expect(find.byKey(const ValueKey('departure.route')), findsNothing);
  });
}
