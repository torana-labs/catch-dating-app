import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/host_work_repository.dart';
import 'package:catch_dating_app/contexts/programmes/domain/host_work_assignment.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'host_today_fixtures.dart';

void main() {
  testWidgets('an account that runs nothing lands on "How will you host?"', (
    tester,
  ) async {
    final harness = await _pump(tester, work: HostWorkShellEntry.none);

    expect(harness.location(), Routes.hostStartScreen.path);
    expect(harness.container.read(hostLandingRoutedProvider('host-1')), isTrue);
  });

  testWidgets('an account with duties only lands on its work', (tester) async {
    final harness = await _pump(tester, work: HostWorkShellEntry.workShell);

    expect(harness.location(), Routes.hostWorkScreen.path);
  });

  testWidgets('after the landing, Today keeps its empty state', (tester) async {
    final harness = await _pump(
      tester,
      work: HostWorkShellEntry.none,
      alreadyRouted: true,
    );

    expect(harness.location(), Routes.hostTodayScreen.path);
    expect(find.text('Create organizer'), findsWidgets);
  });
}

class _Harness {
  _Harness(this.router, this.container);

  final GoRouter router;
  final ProviderContainer container;

  String location() => router.routeInformationProvider.value.uri.path;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  required HostWorkShellEntry work,
  bool alreadyRouted = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1400);
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: Routes.hostTodayScreen.path,
    routes: [
      GoRoute(
        path: Routes.hostTodayScreen.path,
        name: Routes.hostTodayScreen.name,
        builder: (_, _) => HostTodayScreen(now: todayNow),
      ),
      for (final (route, label) in [
        (Routes.hostStartScreen, 'start'),
        (Routes.hostWorkScreen, 'work'),
        (Routes.hostCreateOrganizerScreen, 'setup'),
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          builder: (_, _) => Scaffold(body: Text(label)),
        ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
      hostOperableOrganizersProvider(
        'host-1',
      ).overrideWithValue(const AsyncData(<Organizer>[])),
      hostOrganizerSelectionProvider(
        'host-1',
      ).overrideWithBuild((ref, notifier) => null),
      watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
      hostWorkAssignmentsProvider.overrideWith(
        (ref) => Stream.value(
          HostWorkAssignments(assignments: const [], shellEntry: work),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  if (alreadyRouted) {
    container.read(hostLandingRoutedProvider('host-1').notifier).markRouted();
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return _Harness(router, container);
}
