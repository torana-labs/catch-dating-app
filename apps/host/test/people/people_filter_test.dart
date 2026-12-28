import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

/// People on a phone: the search field and its Filter button change what the
/// list asks for, and the sheet's saved groups open their own page.
void main() {
  /// The People screen, with an answer for Regulars and for "Kabir" besides
  /// the fixtures' everyone. Any other request would read the network and
  /// fail the test.
  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: Routes.hostAudienceScreen.path,
      routes: [
        GoRoute(
          path: Routes.hostAudienceScreen.path,
          name: Routes.hostAudienceScreen.name,
          builder: (context, state) => const HostPeopleScreen(),
        ),
        GoRoute(
          path: Routes.hostSavedAudienceDetailScreen.path,
          name: Routes.hostSavedAudienceDetailScreen.name,
          builder: (context, state) =>
              Text('GROUP PAGE ${state.pathParameters['audienceId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(),
          hostPeopleControllerProvider(
            HostPeopleRequest(
              organizerId: peopleOrganizer.id,
              filter: HostPeopleFilter.regulars,
            ),
          ).overrideWithValue(
            peopleState(
              filter: HostPeopleFilter.regulars,
              people: [
                for (final contact in peopleContacts)
                  if (contact.contactId == 'rk') contact,
              ],
            ),
          ),
          hostPeopleControllerProvider(
            HostPeopleRequest(organizerId: peopleOrganizer.id, search: 'Kabir'),
          ).overrideWithValue(
            peopleState(
              search: 'Kabir',
              people: [
                for (final contact in peopleContacts)
                  if (contact.contactId == 'kr') contact,
              ],
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  CatchSearchField searchField(WidgetTester tester) =>
      tester.widget(find.byKey(const ValueKey('host-people-search')));

  testWidgets('Filter opens the sheet, and Regulars narrows the list behind '
      'it while the sheet stays open', (tester) async {
    await pump(tester);
    expect(searchField(tester).filterCount, 0);
    expect(find.text('Dev Patel'), findsOneWidget);

    await tester.tap(find.text('Filter'));
    await pumpFeatureUi(tester);
    final regulars = find.byKey(const ValueKey('host-people-filter-regulars'));
    expect(find.byType(HostPeopleFilterSheet), findsOneWidget);
    await tester.tap(regulars);
    await pumpFeatureUi(tester);

    expect(find.byType(HostPeopleFilterSheet), findsOneWidget);
    expect(
      tester.widget<CatchMenuRow<HostPeopleFilter>>(regulars).item.selected,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('host-people-filter-done')));
    await pumpFeatureUi(tester);

    expect(find.byType(HostPeopleFilterSheet), findsNothing);
    expect(searchField(tester).filterCount, 1);
    expect(find.bySemanticsLabel('Filter, 1 on'), findsOneWidget);
    expect(find.text('1,284 people, most recent first'), findsOneWidget);
    expect(find.text('Regulars'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Dev Patel'), findsNothing);
  });

  testWidgets('a saved group closes the sheet and opens its page', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Filter'));
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey('host-people-group-trivia')));
    await pumpFeatureUi(tester);
    expect(find.byType(HostPeopleFilterSheet), findsNothing);
    expect(find.text('GROUP PAGE trivia'), findsOneWidget);
  });

  testWidgets('typing in the search asks for the people it matches', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(EditableText), 'Kabir');
    await pumpFeatureUi(tester);
    expect(find.text('Matching “Kabir”, most recent first'), findsOneWidget);
    expect(find.text('Kabir Rao'), findsOneWidget);
    expect(find.text('Rhea Kapoor'), findsNothing);
  });

  testWidgets('the sheet lists each filter and saved group with how many '
      'people it holds', (tester) async {
    final filters = <HostPeopleFilter>[];
    final groups = <HostPeopleGroup>[];
    var done = 0;
    await pumpPeopleBody(
      tester,
      HostPeopleFilterSheet(
        state: peopleState(),
        onFilter: filters.add,
        onOpenRemoved: () {},
        onMore: (_) {},
        onTag: (_) {},
        onReset: () {},
        onSaveAsGroup: () {},
        onOpenGroup: groups.add,
        onDone: () => done++,
      ),
      size: const Size(390, 1000),
    );
    for (final (key, name, people) in [
      ('filter-everyone', 'Everyone', '1,284 people'),
      ('filter-regulars', 'Regulars', '84 people'),
      ('filter-newFaces', 'New', '148 people'),
      ('filter-drifting', 'Drifting', '37 people'),
      ('group-came-3', 'Came 3+ times', '84 people'),
      ('group-trivia', 'Trivia regulars', '61 people'),
      ('group-supper', 'Supper club', '40 people'),
    ]) {
      final row = find.byKey(ValueKey('host-people-$key'));
      for (final text in [name, people]) {
        expect(
          find.descendant(of: row, matching: find.text(text)),
          findsOneWidget,
          reason: '$key: $text',
        );
      }
    }
    await tester.tap(find.byKey(const ValueKey('host-people-filter-drifting')));
    await tester.tap(find.byKey(const ValueKey('host-people-group-trivia')));
    await tester.tap(find.byKey(const ValueKey('host-people-filter-done')));
    expect(filters, [HostPeopleFilter.drifting]);
    expect(groups.single.audienceId, 'trivia');
    expect(done, 1);
  });

  testWidgets('without saved groups the sheet has no Groups section, and a '
      'filter still counting shows only its name', (tester) async {
    await pumpPeopleBody(
      tester,
      HostPeopleFilterSheet(
        state: const HostPeopleState(
          status: HostPeopleStatus.loading,
          filters: [HostPeopleFilterCount(filter: HostPeopleFilter.everyone)],
        ),
        onFilter: (_) {},
        onOpenRemoved: () {},
        onMore: (_) {},
        onTag: (_) {},
        onReset: () {},
        onSaveAsGroup: () {},
        onOpenGroup: (_) {},
        onDone: () {},
      ),
      size: const Size(390, 1000),
    );
    expect(find.text('Everyone'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d people')), findsNothing);
    expect(find.text('Groups'), findsNothing);
  });
}
