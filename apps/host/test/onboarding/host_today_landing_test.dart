import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/programs/staff_invite_fixtures.dart';

void main() {
  testWidgets('an account that runs nothing lands on "How will you host?"', (
    tester,
  ) async {
    final harness = await _pump(tester);

    expect(harness.location(), Routes.hostStartScreen.path);
    expect(harness.container.read(hostLandingRoutedProvider('host-1')), isTrue);
  });

  testWidgets('an account with duties only lands on its work', (tester) async {
    final harness = await _pump(tester, work: HostWorkShellEntry.workShell);

    expect(harness.location(), Routes.hostWorkScreen.path);
  });

  testWidgets('a fresh account lands on "How will you host?" through the real '
      'duties read and no remembered organizer', (tester) async {
    // Only what the app has at this point: a signed-in uid, no organizers,
    // an empty hostAssignmentViews query and no last-organizer record.
    SharedPreferences.setMockInitialValues({});
    final harness = await _pump(tester, freshAccount: true);

    expect(harness.location(), Routes.hostStartScreen.path);
  });

  testWidgets('a duties read that never answers still settles on Today', (
    tester,
  ) async {
    final harness = await _pump(tester, work: null);
    expect(find.text('Create organizer'), findsNothing);

    await pumpFeatureUiFor(tester, CatchMotion.hostLandingReadCap);
    await pumpFeatureUi(tester);

    expect(harness.location(), Routes.hostTodayScreen.path);
    expect(find.text('Create organizer'), findsWidgets);
    expect(harness.container.read(hostLandingRoutedProvider('host-1')), isTrue);
  });

  testWidgets('after the landing, Today keeps its empty state', (tester) async {
    final harness = await _pump(tester, alreadyRouted: true);

    expect(harness.location(), Routes.hostTodayScreen.path);
    expect(find.text('Create organizer'), findsWidgets);
  });

  testWidgets('Today without an organizer still offers a waiting invite', (
    tester,
  ) async {
    await _pump(tester, alreadyRouted: true, invites: [staffInvite()]);

    await tester.tap(find.text('Join'));
    await pumpFeatureUi(tester);

    expect(
      find.text('job ${staffInvite().programId} invite-1'),
      findsOneWidget,
    );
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
  HostWorkShellEntry? work = HostWorkShellEntry.none,
  bool alreadyRouted = false,
  bool freshAccount = false,
  List<ProgramStaffInvite> invites = const [],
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
      staffInviteJobRoute(),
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
      watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
      myProgramStaffInvitesProvider.overrideWith(
        (ref) => Stream.value(invites),
      ),
      if (freshAccount)
        // The real duties query, over a Firestore with no rows for the
        // account, and the real organizer choice with an empty device store.
        firebaseFirestoreProvider.overrideWithValue(FakeFirebaseFirestore())
      else ...[
        hostOrganizerSelectionProvider(
          'host-1',
        ).overrideWithBuild((ref, notifier) => null),
        hostWorkAssignmentsProvider.overrideWith(
          (ref) => switch (work) {
            final entry? => Stream.value(
              HostWorkAssignments(assignments: const [], shellEntry: entry),
            ),
            // A read that never answers.
            null => Stream.fromFuture(Completer<HostWorkAssignments>().future),
          },
        ),
      ],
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
  if (work == null && !freshAccount) {
    // The loading frame animates, so it never goes idle.
    await tester.pump();
    await tester.pump();
  } else {
    await pumpFeatureUi(tester);
  }
  return _Harness(router, container);
}
