import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_host_app/organizer/agent_activity_body.dart';
import 'package:catch_host_app/organizer/agent_activity_screen.dart';
import 'package:catch_host_app/organizer/agents_screen.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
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
import 'package:url_launcher/url_launcher.dart';

import '../support/organizer/organizer_fixtures.dart';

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
  memberUid: organizerHostUid,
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

  final waiting = <AgentApproval>[];
  int approvalReads = 0;
  Object? approvalsError;
  final decisions = <(String, AgentApprovalDecision, String)>[];
  Completer<({AgentApprovalResult result, AgentApproval approval})> decided =
      Completer();

  final pages = <String?, AgentActivityLog>{};
  final activityReads = <(String, String, String?)>[];

  @override
  Future<List<AgentApproval>> approvals() async {
    approvalReads++;
    if (approvalsError case final error?) throw error;
    return [...waiting];
  }

  @override
  Future<({AgentApprovalResult result, AgentApproval approval})> decide(
    AgentApproval approval,
    AgentApprovalDecision decision,
  ) {
    decisions.add((approval.id, decision, approval.previewHash));
    return decided.future;
  }

  @override
  Future<AgentActivityLog> activity({
    required String organizerId,
    required String connectionId,
    String? cursor,
  }) async {
    activityReads.add((organizerId, connectionId, cursor));
    return pages[cursor] ?? (throw StateError('offline'));
  }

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

Finder _disconnectOf(AgentConnection agent) =>
    find.byKey(ValueKey('organizer-agent-disconnect-${agent.id}'));

const _answering = BackendErrorContext(
  service: BackendService.functions,
  action: 'answer an agent request',
);

AgentApproval _request({
  String id = 'ap_1',
  String headline = 'Update to 38 guests of Harbor Night Run',
  List<String> lines = const ['Doors open at 7 now.', 'See you there!'],
  String hash = 'hash-1',
  bool started = false,
  String? eventId,
}) => AgentApproval(
  id: id,
  organizerId: 'lantern-lane',
  agentName: 'Example Agent',
  headline: headline,
  lines: lines,
  previewHash: hash,
  askedAt: DateTime(2026, 12, 22, 14),
  approveBy: DateTime(2026, 12, 23, 14),
  started: started,
  eventId: eventId,
);

Finder _approve([String id = 'ap_1']) =>
    find.byKey(ValueKey('organizer-approval-approve-$id'));
Finder _decline([String id = 'ap_1']) =>
    find.byKey(ValueKey('organizer-approval-decline-$id'));
final _notice = find.byType(CatchNotice);
Finder _inNotice(String text) =>
    find.descendant(of: _notice, matching: find.textContaining(text));

Finder _inDialog(String label) => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is CatchDialog),
  matching: find.text(label),
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Agents agents, {
  String tab = 'agents',
  List<String?>? copied,
  List<Uri>? opened,
  bool opens = true,
  Size size = const Size(390, 1600),
  double textScale = 1,
  Object? sessionError,
  String uid = organizerOwnerUid,
  OrganizerAccess access = const OrganizerAccess(),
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
      GoRoute(
        path: Routes.hostOrganizerHostAgentsScreen.path,
        name: Routes.hostOrganizerHostAgentsScreen.name,
        builder: (_, state) =>
            Text('Agents of ${state.pathParameters['hostId']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value(uid)),
        watchOrganizerAccessProvider(
          'lantern-lane',
        ).overrideWithValue(AsyncData(access)),
        hostOperableOrganizersProvider(
          uid,
        ).overrideWithValue(AsyncData([lanternLane()])),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        watchHostProfileProvider(uid).overrideWith((ref) => Stream.value(null)),
        appPackageInfoProvider.overrideWith(
          (ref) => Future.error(StateError('no package info in tests')),
        ),
        agentConnectionsRepositoryProvider.overrideWithValue(agents),
        if (sessionError != null)
          authenticatedSessionProvider.overrideWithValue(
            AsyncError(sessionError, StackTrace.empty),
          ),
        if (opened != null)
          externalLinkControllerProvider.overrideWithValue(
            ExternalLinkController((
              uri, {
              mode = LaunchMode.platformDefault,
            }) async {
              opened.add(uri);
              return opens;
            }),
          ),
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
    expect(
      find.textContaining('Connected by you on 12 Dec 2026'),
      findsOneWidget,
    );
    expect(find.textContaining('Last active in the past hour'), findsOneWidget);
    expect(
      find.textContaining('See your events · Create private drafts'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Connected by Dev Patel on 30 Nov 2026'),
      findsOneWidget,
    );
    expect(find.textContaining('Last active 5 hours ago'), findsOneWidget);
    expect(find.text('Unnamed agent'), findsOneWidget);
    expect(
      find.textContaining('Connected by a former team member on 4 Sep 2026'),
      findsOneWidget,
    );
    expect(find.textContaining('Last active on 2 Oct 2026'), findsOneWidget);
    expect(find.text('Disconnect'), findsNWidgets(3));
    // Read one by one, each row says whose it is.
    expect(find.bySemanticsLabel('Disconnect, Unnamed agent'), findsOneWidget);
  });

  OrganizerAccess limited(List<String> agents) => OrganizerAccess(
    hosts: const {
      organizerHostUid: ['events', 'door'],
    },
    agentLimits: {organizerHostUid: agents},
  );

  testWidgets('the owner sees whose agents are off and changes them', (
    tester,
  ) async {
    await _pump(tester, _Agents([_mine, _teammate]), access: limited([]));
    expect(
      find.textContaining('Off. You turned off Dev’s agents'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.data ?? '').split('\n').contains('See your events'),
      ),
      findsNothing,
      reason: 'what the agent could do is not said of one that is off',
    );
    expect(find.text('Change access'), findsOneWidget);
    await tester.tap(find.text('Change access'));
    await pumpFeatureUi(tester);
    expect(find.text('Agents of $organizerHostUid'), findsOneWidget);
  });

  testWidgets('a host is told the owner limits or stopped their agents', (
    tester,
  ) async {
    await _pump(
      tester,
      _Agents([_mine]),
      uid: organizerHostUid,
      access: limited(['events']),
    );
    expect(find.text('Meher limits your agents'), findsOneWidget);
    expect(find.text('Change access'), findsNothing);
    expect(
      find.textContaining('See your events · Create private drafts'),
      findsOneWidget,
    );
  });

  testWidgets('a host whose agents are off sees that on each one', (
    tester,
  ) async {
    await _pump(
      tester,
      _Agents([_mine]),
      uid: organizerHostUid,
      access: limited([]),
    );
    expect(find.text('Meher turned off your agents'), findsOneWidget);
    expect(find.textContaining('\nOff'), findsOneWidget);
    expect(
      find.textContaining('See your events · Create private drafts'),
      findsNothing,
    );
  });

  testWidgets('a host with agents off is not given the address', (
    tester,
  ) async {
    await _pump(tester, _Agents(), uid: organizerHostUid, access: limited([]));
    expect(find.text('Agents are off for you'), findsOneWidget);
    expect(find.text('${Brand.webOrigin}/mcp'), findsNothing);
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

  testWidgets('with one connected, the address for another stands below it', (
    tester,
  ) async {
    final copied = <String?>[];
    await _pump(tester, _Agents([_mine]), copied: copied);

    expect(find.text('Connect another'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('organizer-agents-copy')));
    await pumpFeatureUi(tester);
    expect(copied, ['${Brand.webOrigin}/mcp']);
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
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(agents.disconnects, [('lantern-lane', 'mine')]);
    // While it runs it takes no second tap.
    await tester.tapAt(tester.getCenter(_disconnectOf(_mine)));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(_inDialog('Disconnect'), findsNothing);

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

  testWidgets('a second agent is disconnected while the first still is', (
    tester,
  ) async {
    final agents = _Agents([_mine, _teammate]);
    await _pump(tester, agents);
    for (final agent in [_mine, _teammate]) {
      await tester.tap(_disconnectOf(agent));
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      await tester.tap(_inDialog('Disconnect'));
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    }
    expect(agents.disconnects, [
      for (final agent in [_mine, _teammate]) ('lantern-lane', agent.id),
    ]);

    agents.agents.clear();
    agents.answer.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Disconnect'), findsNothing);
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
    // Over its row, not in a message that leaves by itself.
    expect(container.read(catchNoticeControllerProvider).current, isNull);
    expect(find.byType(CatchNotice), findsOneWidget);
    await tester.tap(_disconnectOf(_mine));
    await pumpFeatureUi(tester);
    expect(_inDialog('Disconnect'), findsOneWidget);
  });

  testWidgets('Back goes to the Organizer tab', (tester) async {
    await _pump(tester, _Agents([_mine]), tab: '');
    unawaited(
      GoRouter.of(tester.element(find.byType(OrganizerScreen))).pushNamed(
        Routes.hostOrganizerScreen.name,
        queryParameters: const {'tab': 'agents'},
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.byIcon(CatchIcons.back));
    await pumpFeatureUi(tester);
    expect(find.byType(OrganizerAgentsScreen), findsNothing);
    expect(find.byType(OrganizerScreen), findsOneWidget);
  });

  group('requests from the member\'s agents', () {
    testWidgets('come first, with the whole text and when they run out', (
      tester,
    ) async {
      final agents = _Agents([_mine])..waiting.add(_request());
      await _pump(tester, agents);

      expect(find.text('Waiting for your approval'), findsOneWidget);
      expect(
        find.text('Update to 38 guests of Harbor Night Run'),
        findsOneWidget,
      );
      expect(find.text('Doors open at 7 now.'), findsOneWidget);
      expect(find.text('See you there!'), findsOneWidget);
      expect(
        find.textContaining('Example Agent asked on 22 Dec. Approve by 23 Dec'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Waiting for your approval')).dy,
        lessThan(
          tester
              .getTopLeft(
                find.textContaining('Connected by you on 12 Dec 2026'),
              )
              .dy,
        ),
      );
      expect(agents.decisions, isEmpty);
    });

    testWidgets('a whole event plan is reviewed on its page, never approved '
        'here', (tester) async {
      final opened = <Uri>[];
      final agents = _Agents([_mine])
        ..waiting.add(_request(eventId: 'event-one'));
      await _pump(tester, agents, opened: opened);
      expect(_approve(), findsNothing);
      expect(_decline(), findsOneWidget);
      await tester.tap(find.text('Review the plan'));
      await tester.pump();
      expect(opened.single.path, '/host/events/review/');
      expect(opened.single.queryParameters, {'eventId': 'event-one'});
      expect(agents.decisions, isEmpty);
    });

    testWidgets('a plan that did not open is said by its request', (
      tester,
    ) async {
      await _pump(
        tester,
        _Agents([_mine])..waiting.add(_request(eventId: 'event-one')),
        opened: [],
        opens: false,
      );
      await tester.tap(find.text('Review the plan'));
      await pumpFeatureUi(tester);
      final said = find.textContaining('didn’t open');
      expect(said, findsOneWidget);
      expect(
        tester.getTopLeft(said).dy,
        lessThan(
          tester
              .getTopLeft(
                find.textContaining('Connected by you on 12 Dec 2026'),
              )
              .dy,
        ),
      );
    });

    testWidgets('fit a narrow phone with large text', (tester) async {
      await _pump(
        tester,
        _Agents([_mine])..waiting.add(_request()),
        size: const Size(320, 2400),
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      expect(_approve(), findsOneWidget);
    });

    testWidgets('approving sends the version shown, once, and says what '
        'happened', (tester) async {
      final agents = _Agents([_mine])
        ..waiting.addAll([_request(), _request(id: 'ap_2')]);
      await _pump(tester, agents);

      await tester.tap(_approve());
      await tester.pump();
      // While it runs, it takes no other answer.
      await tester.tap(_decline());
      await tester.pump();
      expect(agents.decisions, [
        ('ap_1', AgentApprovalDecision.approve, 'hash-1'),
      ]);

      agents.waiting.removeAt(0);
      agents.decided.complete((
        result: AgentApprovalResult.approved,
        approval: _request(
          headline: 'Sent to 38 guests',
          lines: const ['38 got the notice in the app.'],
        ),
      ));
      await pumpFeatureUi(tester);
      expect(_inNotice('Sent to 38 guests'), findsOneWidget);
      expect(_inNotice('38 got the notice in the app.'), findsOneWidget);
      expect(_approve(), findsNothing);
      expect(_approve('ap_2'), findsOneWidget);
      expect(agents.approvalReads, 2);
    });

    testWidgets('two are answered quickly, and how each ended is said', (
      tester,
    ) async {
      final agents = _Agents([_mine])
        ..waiting.addAll([_request(), _request(id: 'ap_2')]);
      await _pump(tester, agents);
      final first = agents.decided;
      await tester.tap(_approve());
      await tester.pump();
      final second = agents.decided = Completer();
      await tester.ensureVisible(_decline('ap_2'));
      await tester.tap(_decline('ap_2'));
      await tester.pump();
      expect(agents.decisions, [
        ('ap_1', AgentApprovalDecision.approve, 'hash-1'),
        ('ap_2', AgentApprovalDecision.decline, 'hash-1'),
      ]);

      first.completeError(StateError('offline'));
      second.complete((
        result: AgentApprovalResult.declined,
        approval: _request(id: 'ap_2'),
      ));
      await pumpFeatureUi(tester);
      expect(_notice, findsNWidgets(2));
      expect(_approve(), findsOneWidget);
      expect(_approve('ap_2'), findsNothing);
    });

    testWidgets('an answered request stays gone when the refresh fails', (
      tester,
    ) async {
      final agents = _Agents([_mine])..waiting.add(_request());
      await _pump(tester, agents);
      agents
        ..approvalsError = StateError('offline')
        ..decided.complete((
          result: AgentApprovalResult.declined,
          approval: _request(),
        ));
      await tester.tap(_decline());
      await pumpFeatureUi(tester);

      expect(agents.decisions.single.$2, AgentApprovalDecision.decline);
      expect(_inNotice('Declined. Nothing was sent.'), findsOneWidget);
      expect(_decline(), findsNothing);
    });

    testWidgets('a session that cannot be read leaves the agents and says the '
        'requests could not be loaded', (tester) async {
      await _pump(
        tester,
        _Agents([_mine])..waiting.add(_request()),
        sessionError: StateError('offline'),
      );

      expect(
        find.textContaining('Connected by you on 12 Dec 2026'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('organizer-agent-approvals-failed')),
        findsOneWidget,
      );
    });

    testWidgets('a changed request shows its new version to review, and '
        'approving it sends that one', (tester) async {
      final agents = _Agents([_mine])..waiting.add(_request());
      await _pump(tester, agents);
      final newer = _request(
        headline: 'Update to 41 guests of Harbor Night Run',
        hash: 'hash-2',
      );
      agents
        ..approvalsError = StateError('offline')
        ..decided.complete((
          result: AgentApprovalResult.changed,
          approval: newer,
        ));
      await tester.tap(_approve());
      await pumpFeatureUi(tester);

      expect(
        _inNotice('Something changed since your agent asked.'),
        findsOneWidget,
      );
      expect(find.text(newer.headline), findsOneWidget);
      expect(find.text(_request().headline), findsNothing);

      agents.decided = Completer();
      await tester.tap(_approve());
      await tester.pump();
      expect(agents.decisions.last.$3, 'hash-2');
    });

    testWidgets('a request that is over goes, and a refusal keeps it with '
        'the reason', (tester) async {
      final agents = _Agents([_mine])
        ..waiting.addAll([_request(), _request(id: 'ap_2')]);
      await _pump(tester, agents);
      agents.decided.future.ignore();
      agents.decided.completeError(
        const BackendOperationException(
          code: AgentApprovalErrorCodes.gone,
          message: 'Not waiting anymore.',
          context: _answering,
        ),
      );
      await tester.tap(_approve());
      await pumpFeatureUi(tester);
      expect(_inNotice('This request isn’t waiting anymore.'), findsOneWidget);
      expect(_approve(), findsNothing);

      agents.decided = Completer()
        ..future.ignore()
        ..completeError(
          const BackendOperationException(
            code: AgentApprovalErrorCodes.refused,
            message: 'The event was cancelled. Nothing was sent.',
            context: _answering,
          ),
        );
      await tester.tap(_approve('ap_2'));
      await pumpFeatureUi(tester);
      expect(
        _inNotice('The event was cancelled. Nothing was sent.'),
        findsOneWidget,
      );
      expect(_approve('ap_2'), findsOneWidget);
    });

    testWidgets('no answer keeps the request to try again, and one that '
        'started can only be finished', (tester) async {
      final agents = _Agents([_mine])..waiting.add(_request());
      await _pump(tester, agents);
      await tester.tap(_approve());
      await tester.pump();
      agents.waiting[0] = _request(started: true);
      agents.decided.completeError(TimeoutException('no answer'));
      await pumpFeatureUi(tester);

      expect(_inNotice('Your guests won’t get it twice.'), findsOneWidget);
      expect(tester.widget<CatchButton>(_approve()).onPressed, isNotNull);
      expect(_decline(), findsNothing);
    });

    testWidgets('that cannot be read say so beside the agents', (tester) async {
      final agents = _Agents([_mine])
        ..waiting.add(_request())
        ..approvalsError = StateError('offline');
      await _pump(tester, agents);
      expect(
        find.text('Requests from your agents could not load.'),
        findsOneWidget,
      );
      expect(find.text('Example Agent'), findsOneWidget);

      agents.approvalsError = null;
      await tester.tap(find.text('Try again'));
      await pumpFeatureUi(tester);
      expect(_approve(), findsOneWidget);
    });
  });

  group('activity', () {
    AgentActivityEntry entry(
      String id,
      String action,
      AgentActivityOutcome? outcome, {
      int people = 0,
    }) => AgentActivityEntry(
      id: id,
      action: action,
      outcome: outcome,
      people: people,
      at: DateTime(2026, 12, 22, 14, 5),
    );

    testWidgets('opens from the agent, loads more and goes back', (
      tester,
    ) async {
      final agents = _Agents([_mine])
        ..pages[null] = AgentActivityLog(
          entries: [
            entry('a', 'people.search', AgentActivityOutcome.done, people: 48),
            entry('b', 'message.event-update', AgentActivityOutcome.asked),
          ],
          peopleToday: 48,
          filesToday: 1,
          nextCursor: 'next',
        );
      await _pump(tester, agents);
      await tester.tap(
        find.byKey(const ValueKey('organizer-agent-activity-mine')),
      );
      await pumpFeatureUi(tester);

      expect(find.byType(OrganizerAgentActivityScreen), findsOneWidget);
      expect(agents.activityReads, [('lantern-lane', 'mine', null)]);
      expect(find.text('Example Agent'), findsOneWidget);
      expect(find.text('Today: 48 people · 1 file'), findsOneWidget);
      expect(find.text('Searched your people'), findsOneWidget);
      expect(find.textContaining('48 people'), findsNWidgets(2));
      expect(find.textContaining('· Asked you'), findsOneWidget);

      // A page that fails keeps what is shown and can be asked for again.
      final more = find.byKey(const ValueKey('organizer-agent-activity-more'));
      await tester.tap(more);
      await pumpFeatureUi(tester);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Searched your people'), findsOneWidget);

      agents.pages['next'] = AgentActivityLog(
        entries: [
          entry('b', 'message.event-update', AgentActivityOutcome.asked),
          entry('c', 'moonbeams.send', null),
        ],
        peopleToday: 48,
        filesToday: 1,
        nextCursor: null,
      );
      await tester.tap(more);
      await pumpFeatureUi(tester);
      expect(find.text('Wrote a message to guests'), findsOneWidget);
      expect(find.text('Used a tool'), findsOneWidget);
      expect(more, findsNothing);

      await tester.tap(find.byIcon(CatchIcons.back));
      await pumpFeatureUi(tester);
      expect(find.byType(OrganizerAgentsScreen), findsOneWidget);
    });

    testWidgets('with nothing done says so', (tester) async {
      final agents = _Agents([_mine])
        ..pages[null] = const AgentActivityLog(
          entries: [],
          peopleToday: 0,
          filesToday: 0,
          nextCursor: null,
        );
      await _pump(tester, agents, tab: 'agents&agentId=mine');
      expect(find.text('Nothing yet.'), findsOneWidget);
      expect(find.text('Today: 0 people'), findsOneWidget);
    });

    testWidgets('names everything an agent can do', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final catalog =
          jsonDecode(
                File(
                  '../../contracts/commands/catalog.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>;
      final ids = [
        for (final command in catalog['commands']! as List)
          if (((command as Map)['surfaces'] as List).contains('agent'))
            command['commandId'] as String,
        for (final read in catalog['reads']! as List)
          (read as Map)['readId'] as String,
        'approvals.status',
      ];
      expect(ids, hasLength(greaterThan(10)));
      for (final id in ids) {
        expect(
          organizerAgentActionLabel(l10n, id),
          isNot('Used a tool'),
          reason: id,
        );
      }
    });
  });
}
