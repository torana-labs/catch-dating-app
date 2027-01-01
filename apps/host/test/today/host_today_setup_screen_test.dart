import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_host_app/today/host_today_setup_section.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/today/host_today_setup_fixtures.dart';

/// Today with the real setup reads, and the screens its steps open as their
/// addresses.
Future<SetupPreferences> _pump(
  WidgetTester tester, {
  HostTodayState today = const HostTodayState(status: HostTodayStatus.empty),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 2400);
  addTearDown(tester.view.reset);
  final preferences = SetupPreferences();
  final router = GoRouter(
    initialLocation: Routes.hostTodayScreen.path,
    routes: [
      GoRoute(
        path: Routes.hostTodayScreen.path,
        name: Routes.hostTodayScreen.name,
        builder: (_, _) => HostTodayScreen(now: todayNow),
      ),
      for (final route in [
        Routes.hostAddCustomerScreen,
        Routes.hostEventRehearsalStartScreen,
        Routes.hostOrganizerScreen,
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          builder: (_, state) => Text('${state.uri}'),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...setupOverrides(preferences: preferences),
        uidProvider.overrideWith((ref) => Stream.value(setupHostUid)),
        hostOperableOrganizersProvider(
          setupHostUid,
        ).overrideWithValue(AsyncData([setupOrganizer()])),
        hostOrganizerSelectionProvider(
          setupHostUid,
        ).overrideWithBuild((ref, notifier) => null),
        watchHostProfileProvider(
          setupHostUid,
        ).overrideWith((ref) => const Stream.empty()),
        hostTodayControllerProvider.overrideWith((ref, request) => today),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return preferences;
}

void main() {
  setUpAll(loadCatchTestFonts);

  for (final (step, address) in [
    ('Add people you know', '/host/audience/people/new?organizerId=org-1'),
    (
      'Run a practice event',
      '/host/organizers/org-1/rehearsals/new?source=custom',
    ),
    ('Put your page online', '/host/organizer?organizerId=org-1&tab=page'),
  ]) {
    testWidgets('$step opens where it is done', (tester) async {
      await _pump(tester);
      await tester.tap(find.text(step));
      await pumpFeatureUi(tester);
      expect(find.text(address), findsOneWidget);
    });
  }

  testWidgets('Hide takes the steps away and remembers it', (tester) async {
    final preferences = await _pump(tester);
    // After what needs the host, before the week.
    expect(
      tester.getTopLeft(find.text('When you have time')).dy,
      inInclusiveRange(
        tester.getTopLeft(find.text('Needs you')).dy,
        tester.getTopLeft(find.text('This week')).dy,
      ),
    );
    await tester.tap(find.text('Hide'));
    await pumpFeatureUi(tester);
    expect(find.byType(HostTodaySetupSection), findsNothing);
    expect(preferences.saved.values.single.skipped, isTrue);
  });

  testWidgets('nothing is asked while an event is live', (tester) async {
    HostTodayState day({required bool live}) => HostTodayState(
      status: HostTodayStatus.content,
      tonight: HostTodayTonight(
        event: todayEvent('tonight', start: DateTime(2026, 10, 27, 17)),
        isLive: live,
      ),
    );
    await _pump(tester, today: day(live: true));
    expect(find.byType(HostTodaySetupSection), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, today: day(live: false));
    expect(find.byType(HostTodaySetupSection), findsOneWidget);
  });
}
