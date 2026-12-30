import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/team/access_screen.dart';
import 'package:catch_host_app/organizer/team/host_agents_screen.dart';
import 'package:catch_host_app/organizer/team/invite_screen.dart';
import 'package:catch_host_app/organizer/team_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'organizer_fixtures.dart';

final teamNow = DateTime(2026, 12, 28, 15);

class TeamAgents extends Fake implements AgentConnectionsRepository {
  TeamAgents(this.agents);

  List<AgentConnection> agents;
  Object? error;

  @override
  Future<List<AgentConnection>> list(String organizerId) async {
    if (error case final error?) throw error;
    return agents;
  }
}

/// Where a test opens the team at.
const teamPath = '/team';
const teamInvitePath = '/team/invite';
const teamHostPath = '/team/hosts/$organizerHostUid';
const teamHostAgentsPath = '$teamHostPath/agents';

/// The team and the screens over it, stacked as the app stacks them, for
/// Lantern Lane Social: Meher owns it and Dev Patel hosts.
Future<FakeOrganizersRepository> pumpOrganizerTeam(
  WidgetTester tester, {
  String at = teamPath,
  String uid = organizerOwnerUid,
  OrganizerAccess access = const OrganizerAccess(),
  TeamAgents? agents,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final organizer = lanternLane();
  final repository = FakeOrganizersRepository()..access = access;
  final router = GoRouter(
    initialLocation: at,
    routes: [
      GoRoute(
        path: teamPath,
        name: Routes.hostOrganizerTeamScreen.name,
        builder: (_, _) => OrganizerTeamScreen(organizerId: organizer.id),
        routes: [
          GoRoute(
            path: 'invite',
            name: Routes.hostOrganizerInviteScreen.name,
            builder: (_, _) => OrganizerInviteScreen(organizerId: organizer.id),
          ),
          GoRoute(
            path: 'hosts/:hostId',
            name: Routes.hostOrganizerHostAccessScreen.name,
            builder: (_, state) => OrganizerHostAccessScreen(
              organizerId: organizer.id,
              hostId: state.pathParameters['hostId']!,
            ),
            routes: [
              GoRoute(
                path: 'agents',
                name: Routes.hostOrganizerHostAgentsScreen.name,
                builder: (_, state) => OrganizerHostAgentsScreen(
                  organizerId: organizer.id,
                  hostId: state.pathParameters['hostId']!,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/organizer',
        name: Routes.hostOrganizerScreen.name,
        builder: (_, state) => Text('Opened ${state.uri.query}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        organizersRepositoryProvider.overrideWith((ref) => repository),
        agentConnectionsRepositoryProvider.overrideWithValue(
          agents ?? TeamAgents(const []),
        ),
        uidProvider.overrideWith((ref) => Stream.value(uid)),
        hostOperableOrganizersProvider(
          uid,
        ).overrideWithValue(AsyncData([organizer])),
        appClockProvider.overrideWithValue(AppClock.custom(() => teamNow)),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        routerConfig: router,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return repository;
}

/// Taps [text], or the button with [key], and lets the screen settle.
Future<void> tapTeam(WidgetTester tester, Object target) async {
  await tester.tap(target is String ? find.text(target) : target as Finder);
  await pumpFeatureUi(tester);
}

Finder teamKey(String key) => find.byKey(ValueKey<String>(key));

/// [label] inside the open question.
Finder inTeamDialog(String label) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is CatchDialog),
  matching: find.text(label),
);
