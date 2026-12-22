import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_host_app/organizer/agents_screen.dart';
import 'package:catch_host_app/organizer/settings_screen.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/hosts/organizer/organizer_fixtures.dart';

final _now = DateTime(2026, 12, 22, 15);

final _mine = AgentConnection(
  id: 'mine',
  agentName: 'Example Agent',
  memberName: 'Meher',
  mine: true,
  scopeTitles: const ['See your events', 'Create private drafts'],
  connectedAt: DateTime(2026, 12, 12),
  lastActiveAt: _now.subtract(const Duration(minutes: 20)),
);
final _teammate = AgentConnection(
  id: 'teammate',
  agentName: 'Example Planner',
  memberName: 'Dev Patel',
  mine: false,
  scopeTitles: const ['See your events'],
  connectedAt: DateTime(2026, 11, 30),
  lastActiveAt: _now.subtract(const Duration(hours: 5)),
);
final _former = AgentConnection(
  id: 'former',
  agentName: null,
  memberName: null,
  mine: false,
  scopeTitles: const [],
  connectedAt: DateTime(2026, 9, 4),
  lastActiveAt: DateTime(2026, 10, 2),
);

class _Agents extends Fake implements AgentConnectionsRepository {
  _Agents([List<AgentConnection> agents = const []]) : agents = [...agents];

  final List<AgentConnection> agents;
  final reads = <String>[];
  final disconnects = <(String, String)>[];
  Object? listError;
  Completer<void> answer = Completer<void>();

  @override
  Future<List<AgentConnection>> list(String organizerId) async {
    reads.add(organizerId);
    if (listError case final error?) throw error;
    return [...agents];
  }

  @override
  Future<void> disconnect({
    required String organizerId,
    required String connectionId,
  }) {
    disconnects.add((organizerId, connectionId));
    return answer.future;
  }
}

Finder _disconnectOf(AgentConnection agent) => find.descendant(
  of: find.byKey(ValueKey('organizer-agent-${agent.id}')),
  matching: find.byType(CatchButton),
);

Finder _inDialog(String label) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is CatchDialog),
  matching: find.text(label),
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Agents agents, {
  String tab = 'agents',
  List<String?>? copied,
  Size size = const Size(390, 1600),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final path = Routes.hostOrganizerScreen.path;
  final router = GoRouter(
    initialLocation: '$path?tab=$tab',
    routes: [
      GoRoute(
        path: path,
        name: Routes.hostOrganizerScreen.name,
        builder: (_, state) => hostOrganizerScreenForUri(state.uri),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value(organizerOwnerUid)),
        hostOperableOrganizersProvider(
          organizerOwnerUid,
        ).overrideWithValue(AsyncData([lanternLane()])),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        watchHostProfileProvider(
          organizerOwnerUid,
        ).overrideWith((ref) => Stream.value(null)),
        appPackageInfoProvider.overrideWith(
          (ref) => Future.error(StateError('no package info in tests')),
        ),
        agentConnectionsRepositoryProvider.overrideWithValue(agents),
        appClockProvider.overrideWithValue(AppClock.custom(() => _now)),
        clipboardSetterProvider.overrideWithValue(
          (data) async => copied?.add(data.text),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: catchNoticeOverlayBuilder,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return ProviderScope.containerOf(tester.element(find.byType(CatchScreen)));
}

void main() {
  testWidgets('says who connected each agent, when it was active and what it '
      'can do', (tester) async {
    final agents = _Agents([_mine, _teammate, _former]);
    await _pump(tester, agents);

    expect(agents.reads, ['lantern-lane']);
    expect(find.text('Connected agents'), findsOneWidget);
    expect(find.text('Example Agent'), findsOneWidget);
    expect(find.text('Connected by you on Dec 12, 2026'), findsOneWidget);
    expect(find.text('Last active in the past hour'), findsOneWidget);
    expect(find.text('See your events, Create private drafts'), findsOneWidget);
    expect(find.text('Connected by Dev Patel on Nov 30, 2026'), findsOneWidget);
    expect(find.text('Last active 5 hours ago'), findsOneWidget);
    expect(find.text('Unnamed agent'), findsOneWidget);
    expect(
      find.text('Connected by a former team member on Sep 4, 2026'),
      findsOneWidget,
    );
    expect(find.text('Last active on Oct 2, 2026'), findsOneWidget);
    expect(find.text('Disconnect'), findsNWidgets(3));
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    await _pump(
      tester,
      _Agents([_mine, _teammate, _former]),
      size: const Size(320, 2400),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(OrganizerAgentsScreen), findsOneWidget);
  });

  testWidgets('with none, gives the address to add and copies it', (
    tester,
  ) async {
    final copied = <String?>[];
    final container = await _pump(tester, _Agents(), copied: copied);

    expect(find.text('No agents connected'), findsOneWidget);
    expect(find.text('${Brand.webOrigin}/mcp'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('organizer-agents-copy')));
    await pumpFeatureUi(tester);
    expect(copied, ['${Brand.webOrigin}/mcp']);
    expect(
      container.read(catchNoticeControllerProvider).current?.title,
      'Address copied',
    );
  });

  testWidgets('a failed read offers another try', (tester) async {
    final agents = _Agents([_mine])..listError = StateError('offline');
    await _pump(tester, agents);

    expect(find.byType(CatchErrorState), findsOneWidget);
    expect(find.text('No agents connected'), findsNothing);
    agents.listError = null;
    await tester.tap(
      find.descendant(
        of: find.byType(CatchErrorState),
        matching: find.byType(CatchButton),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Example Agent'), findsOneWidget);
    expect(agents.reads, hasLength(2));
  });

  testWidgets('disconnects once, after asking, and the agent goes', (
    tester,
  ) async {
    final agents = _Agents([_mine, _teammate]);
    final container = await _pump(tester, agents);

    await tester.tap(_disconnectOf(_mine));
    await pumpFeatureUi(tester);
    expect(find.text('Disconnect Example Agent?'), findsOneWidget);
    expect(
      find.text(
        'It loses access right away. To use it again, connect it again from '
        'the agent.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Keep connected'));
    await pumpFeatureUi(tester);
    expect(agents.disconnects, isEmpty);

    await tester.tap(_disconnectOf(_mine));
    await pumpFeatureUi(tester);
    await tester.tap(_inDialog('Disconnect'));
    await pumpFeatureUi(tester);
    expect(agents.disconnects, [('lantern-lane', 'mine')]);
    // While it runs, no agent's button takes a tap, this one's included.
    for (final agent in [_mine, _teammate]) {
      expect(
        tester.widget<CatchButton>(_disconnectOf(agent)).onPressed,
        isNull,
      );
    }

    agents.agents.remove(_mine);
    agents.answer.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Example Agent'), findsNothing);
    expect(find.text('Example Planner'), findsOneWidget);
    expect(agents.reads, hasLength(2));
    expect(
      container.read(catchNoticeControllerProvider).current?.title,
      'Example Agent is disconnected',
    );
  });

  testWidgets('a failed refresh does not bring a disconnected agent back', (
    tester,
  ) async {
    final agents = _Agents([_mine, _teammate]);
    await _pump(tester, agents);
    await tester.tap(_disconnectOf(_mine));
    await pumpFeatureUi(tester);
    agents
      ..listError = StateError('offline')
      ..answer.complete();
    await tester.tap(_inDialog('Disconnect'));
    await pumpFeatureUi(tester);

    expect(agents.reads, hasLength(2));
    expect(find.text('Example Agent'), findsNothing);
    expect(find.text('Example Planner'), findsOneWidget);
  });

  testWidgets('a failed disconnect keeps the agent and says so', (
    tester,
  ) async {
    final agents = _Agents([_mine]);
    final container = await _pump(tester, agents);
    await tester.tap(_disconnectOf(_mine));
    await pumpFeatureUi(tester);
    await tester.tap(_inDialog('Disconnect'));
    await tester.pump();
    agents.answer.completeError(StateError('offline'));
    await pumpFeatureUi(tester);

    expect(find.text('Example Agent'), findsWidgets);
    expect(agents.reads, hasLength(1));
    expect(
      container.read(catchNoticeControllerProvider).current?.tone,
      CatchNoticeTone.danger,
    );
    expect(
      tester.widget<CatchButton>(_disconnectOf(_mine)).onPressed,
      isNotNull,
    );
  });

  testWidgets('Settings opens the agents of its organizer, and back returns', (
    tester,
  ) async {
    final agents = _Agents([_mine]);
    await _pump(tester, agents, tab: 'settings');
    expect(find.byType(OrganizerSettingsScreen), findsOneWidget);
    expect(agents.reads, isEmpty);

    await tester.tap(find.byKey(const ValueKey('settings-row-agents')));
    await pumpFeatureUi(tester);
    expect(find.byType(OrganizerAgentsScreen), findsOneWidget);
    expect(agents.reads, ['lantern-lane']);

    await tester.tap(find.bySemanticsLabel('Back'));
    await pumpFeatureUi(tester);
    expect(find.byType(OrganizerSettingsScreen), findsOneWidget);
  });
}
