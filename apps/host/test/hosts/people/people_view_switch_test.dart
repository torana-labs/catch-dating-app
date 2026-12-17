import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/routing/host_router.dart' as app_router;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/hosts/people/people_captures.dart';
import '../../support/hosts/people/people_fixtures.dart';

/// Switching the People tab's views (People, Messages, Forms) changes the
/// view, never the page: before, Messages lived on another route, so the
/// whole screen slid in and its header and filters reset.
void main() {
  Future<GoRouter> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '${Routes.hostAudienceScreen.path}?view=people',
      routes: [
        GoRoute(
          path: Routes.hostAudienceScreen.path,
          name: Routes.hostAudienceScreen.name,
          builder: (context, state) =>
              app_router.hostPeopleScreenForUri(state.uri),
        ),
        // A switch that navigated here would fail the test.
        GoRoute(
          path: Routes.hostInboxScreen.path,
          name: Routes.hostInboxScreen.name,
          builder: (context, state) => const Text('INBOX PAGE'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(),
          appClockProvider.overrideWithValue(AppClock.custom(() => peopleNow)),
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

  Finder switcherItem(String label) => find.descendant(
    of: find.byKey(const ValueKey<String>('catch_view_screen.switcher')),
    matching: find.text(label),
  );

  testWidgets('a view switch keeps the route, the page and the header', (
    tester,
  ) async {
    final router = await pump(tester);
    final screen = tester.state(find.byType(HostPeopleScreen));
    final pages = router.routerDelegate.currentConfiguration.matches.length;
    expect(find.text('Rhea Kapoor'), findsOneWidget);

    await tester.tap(switcherItem('Messages'));
    // One frame: a page transition would show two People screens now.
    await tester.pump();
    expect(find.byType(HostPeopleScreen), findsOneWidget);
    await pumpFeatureUi(tester);

    final uri = router.routerDelegate.currentConfiguration.uri;
    expect(uri.path, Routes.hostAudienceScreen.path);
    expect(uri.queryParameters['view'], 'messages');
    expect(
      router.routerDelegate.currentConfiguration.matches,
      hasLength(pages),
    );
    expect(find.text('INBOX PAGE'), findsNothing);
    // The same screen, with one header whose title never changed.
    expect(tester.state(find.byType(HostPeopleScreen)), same(screen));
    expect(find.byType(CatchTopBar), findsOneWidget);
    expect(find.text('Zoya Merchant'), findsOneWidget);
    // The header carries the view's own action.
    expect(
      find.byKey(const ValueKey<String>('host-messages-compose')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('host-people-add')), findsNothing);

    await tester.tap(switcherItem('People'));
    await pumpFeatureUi(tester);
    expect(tester.state(find.byType(HostPeopleScreen)), same(screen));
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    // Messages stays alive offstage, so it comes back as it was left.
    expect(find.text('Zoya Merchant', skipOffstage: false), findsOneWidget);
    expect(find.text('Zoya Merchant'), findsNothing);
  });

  testWidgets('a plain inbox link opens the People route on Messages', (
    tester,
  ) async {
    expect(
      app_router.hostInboxRedirect(
        Uri.parse('${Routes.hostInboxScreen.path}?organizerId=org-1'),
      ),
      '${Routes.hostAudienceScreen.path}?organizerId=org-1&view=messages',
    );
    expect(
      app_router.hostInboxRedirect(
        Uri.parse(
          '${Routes.hostInboxScreen.path}?programId=p-1&segment=prospective',
        ),
      ),
      '${Routes.hostAudienceScreen.path}'
      '?programId=p-1&segment=prospective&view=messages',
    );
    // Conversations, Sends and compose stay on the inbox route.
    for (final query in [
      'threadId=uid:guest',
      'workspace=campaigns',
      'eventId=event-1',
    ]) {
      expect(
        app_router.hostInboxRedirect(
          Uri.parse('${Routes.hostInboxScreen.path}?$query'),
        ),
        isNull,
        reason: query,
      );
    }
  });
}
