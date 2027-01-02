import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/onboarding/host_start_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../support/programs/staff_invite_fixtures.dart';

const _none = HostWorkAssignments(
  assignments: [],
  shellEntry: HostWorkShellEntry.none,
);

void main() {
  testWidgets('offers both ways in, with the number to share', (tester) async {
    final shared = <ShareParams>[];
    await _pump(
      tester,
      share: (params) async {
        shared.add(params);
      },
    );

    expect(find.byKey(const ValueKey('host-start-own')), findsOneWidget);
    expect(find.text('Join a team'), findsOneWidget);
    expect(find.text('+91 98200 00000'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('host-start-share-number')));
    await pumpFeatureUi(tester);
    expect(shared.single.text, contains('+91 98200 00000'));
  });

  testWidgets('"Start your own" opens organizer setup', (tester) async {
    await _pump(tester);

    await tester.tap(find.byKey(const ValueKey('host-start-own')));
    await pumpFeatureUi(tester);

    // Setup is pushed over the chooser, so the chooser waits underneath.
    expect(find.text('setup'), findsOneWidget);
  });

  testWidgets('"Not now" leaves for Today and marks the landing done', (
    tester,
  ) async {
    final harness = await _pump(tester);

    await tester.tap(find.text('Not now'));
    await pumpFeatureUi(tester);

    expect(harness.location(), Routes.hostTodayScreen.path);
    expect(harness.container.read(hostLandingRoutedProvider('host-1')), isTrue);
  });

  testWidgets('an organizer adding this number moves on to Today', (
    tester,
  ) async {
    final organizers = StreamController<List<Organizer>>();
    addTearDown(organizers.close);
    final harness = await _pump(tester, organizers: organizers.stream);
    organizers.add(const []);
    await pumpFeatureUi(tester);
    expect(harness.location(), Routes.hostStartScreen.path);

    organizers.add([buildOrganizer()]);
    await pumpFeatureUi(tester);

    expect(harness.location(), Routes.hostTodayScreen.path);
  });

  testWidgets('an invite waiting for this number opens its program', (
    tester,
  ) async {
    await _pump(tester, invites: Stream.value([staffInvite()]));

    expect(find.text(staffInvite().programTitle!), findsOneWidget);
    await tester.tap(find.text('Join'));
    await pumpFeatureUi(tester);

    expect(
      find.text('job ${staffInvite().programId} invite-1'),
      findsOneWidget,
    );
  });

  testWidgets('invites that fail to load say so and keep both ways in', (
    tester,
  ) async {
    await _pump(tester, invites: Stream.error(StateError('offline')));

    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.byKey(const ValueKey('host-start-own')), findsOneWidget);
    expect(find.byKey(const ValueKey('host-start-join')), findsOneWidget);
  });

  testWidgets('a duty granted to the account moves on to its work', (
    tester,
  ) async {
    final harness = await _pump(
      tester,
      work: const HostWorkAssignments(
        assignments: [],
        shellEntry: HostWorkShellEntry.workShell,
      ),
    );

    expect(harness.location(), Routes.hostWorkScreen.path);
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
  Stream<List<Organizer>>? organizers,
  HostWorkAssignments work = _none,
  Stream<List<ProgramStaffInvite>>? invites,
  ExternalShareLauncher? share,
}) async {
  final router = GoRouter(
    initialLocation: Routes.hostStartScreen.path,
    routes: [
      GoRoute(
        path: Routes.hostStartScreen.path,
        name: Routes.hostStartScreen.name,
        builder: (_, _) => const HostStartScreen(),
      ),
      staffInviteJobRoute(),
      for (final (route, label) in [
        (Routes.hostTodayScreen, 'today'),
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
    retry: (_, _) => null,
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
      if (share != null) externalShareLauncherProvider.overrideWithValue(share),
      hostSignedInPhoneProvider.overrideWithValue('+91 98200 00000'),
      _organizerFeed.overrideWith(
        (ref) => organizers ?? Stream.value(const <Organizer>[]),
      ),
      hostOperableOrganizersProvider(
        'host-1',
      ).overrideWith((ref) => ref.watch(_organizerFeed)),
      hostWorkAssignmentsProvider.overrideWith((ref) => Stream.value(work)),
      myProgramStaffInvitesProvider.overrideWith(
        (ref) => invites ?? Stream.value(const []),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return _Harness(router, container);
}

/// The live organizer read the screen watches, fed by each test.
final _organizerFeed = StreamProvider<List<Organizer>>(
  (ref) => Stream.value(const <Organizer>[]),
);
