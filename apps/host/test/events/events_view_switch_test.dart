import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/events_controller.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';

/// Upcoming and Past are views of one Events screen: a switch
/// rewrites `?view=` on the same route and keeps the page, its header and
/// the views already shown.
void main() {
  final organizer = HostOperationsFixtures.primaryOrganizer;
  final uid = organizer.hostUserId!;

  Future<GoRouter> pump(WidgetTester tester, {String query = ''}) async {
    tester.view.physicalSize = const Size(390, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '${Routes.hostEventsScreen.path}$query',
      routes: [
        GoRoute(
          path: Routes.hostEventsScreen.path,
          name: Routes.hostEventsScreen.name,
          builder: (context, state) => HostEventsTabScreen(
            view: hostEventsViewFromName(state.uri.queryParameters['view']),
            now: eventsNow,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(uid)),
          hostOperableOrganizersProvider(
            uid,
          ).overrideWithValue(AsyncData([organizer])),
          hostEventsControllerProvider(
            HostEventsRequest(organizerId: organizer.id, now: eventsNow),
          ).overrideWithValue(eventsReady()),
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
    return router;
  }

  Finder option(String label) => find.descendant(
    of: find.byKey(const ValueKey<String>('catch_view_screen.switcher')),
    matching: find.textContaining(label),
  );

  testWidgets('a view switch keeps the route, the page and the header', (
    tester,
  ) async {
    final router = await pump(tester);
    final screen = tester.state(find.byType(HostEventsTabScreen));
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    // The switcher rides in the header, with each list's count.
    expect(
      find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.byKey(const ValueKey('catch_view_screen.switcher')),
      ),
      findsOneWidget,
    );

    await tester.tap(option('Past'));
    await tester.pump();
    // One frame later: a page transition would show two Events screens.
    expect(find.byType(HostEventsTabScreen), findsOneWidget);
    await pumpFeatureUi(tester);

    final uri = router.routerDelegate.currentConfiguration.uri;
    expect(uri.path, Routes.hostEventsScreen.path);
    expect(uri.queryParameters['view'], 'past');
    expect(tester.state(find.byType(HostEventsTabScreen)), same(screen));
    expect(find.byType(CatchTopBar), findsOneWidget);
    expect(find.text('Sunday Social Run'), findsOneWidget);

    await tester.tap(option('Upcoming'));
    await pumpFeatureUi(tester);
    expect(
      router.routerDelegate.currentConfiguration.uri.queryParameters,
      isNot(contains('view')),
    );
    expect(tester.state(find.byType(HostEventsTabScreen)), same(screen));
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    // Past stays built offstage.
    expect(find.text('Sunday Social Run', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a link names the view it opens on', (tester) async {
    await pump(tester, query: '?view=past');
    expect(find.text('Sunday Social Run'), findsOneWidget);
    expect(find.text('Tuesday Trivia Night'), findsNothing);
    expect(hostEventsViewFromName('nonsense'), HostEventsView.upcoming);
    // Drafts had a view of its own; its links open Upcoming, which has them.
    expect(hostEventsViewFromName('drafts'), HostEventsView.upcoming);
  });
}
