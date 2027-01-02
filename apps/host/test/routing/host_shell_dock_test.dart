import 'dart:async';

import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/saved_group_screen.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart' show groupThreads;
import '../ui_captures/shared/host_routed_shell_capture.dart';

/// The Host app's own router and shell: a page with a dock, and a conversation
/// with its composer, take the place of the tab bar on a phone, and leaving
/// them brings the tabs back.

const _phone = Size(390, 844);
const _homeIndicator = 34.0;

final _organizer = HostOperationsFixtures.primaryOrganizer;
final _savedGroup =
    '${Routes.hostSavedAudienceDetailScreen.path.replaceFirst(':audienceId', 'trivia')}'
    '?organizerId=${_organizer.id}';
final _tabBar = find.byKey(AppShellKeys.navigationBar);
final _dockSlot = find.byKey(const ValueKey<String>('catch_screen.dock'));

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Future<GoRouter> _pumpHost(
  WidgetTester tester, {
  required String location,
  Size size = _phone,
  List<Object> overrides = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  AppConfig.configureEntrypointRole(AppRole.host);
  addTearDown(AppConfig.resetEntrypointRoleOverrideForTesting);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(bottom: _homeIndicator);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
        ...hostOperationsProviderOverrides(),
        ...hostPeopleCaptureOverrides(),
        ...overrides,
        initialAppLocationProvider.overrideWith((ref) => location),
      ].cast<Override>(),
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: AppTheme.light.copyWith(platform: defaultTargetPlatform),
          routerConfig: ref.watch(hostGoRouterProvider),
          builder: catchNoticeOverlayBuilder,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return GoRouter.of(tester.element(find.byType(CatchAppShell)));
}

bool _dockShown(WidgetTester tester) => tester
    .widgetList<Visibility>(
      find.ancestor(of: _dockSlot, matching: find.byType(Visibility)),
    )
    .any((slot) => slot.visible);

/// Pumps one frame at a time until nothing moves: no frame shows both bars,
/// and the dock never changes place.
Future<void> _settleFrameByFrame(WidgetTester tester) async {
  final bottoms = <double>{};
  await tester.pump();
  for (var frame = 0; frame < 120; frame += 1) {
    final dock = _dockShown(tester);
    expect(
      dock && _tabBar.evaluate().isNotEmpty,
      isFalse,
      reason: 'frame $frame shows the dock and the tab bar',
    );
    if (dock) bottoms.add(tester.getRect(find.byType(CatchDock)).bottom);
    if (!tester.binding.hasScheduledFrame) break;
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 16));
  }
  expect(bottoms.length, lessThanOrEqualTo(1), reason: '$bottoms');
}

void _expectDockInPlaceOfTabs(WidgetTester tester) {
  expect(_tabBar, findsNothing);
  expect(_dockShown(tester), isTrue);
  expect(tester.getRect(find.byType(CatchDock)).bottom, _phone.height);
}

/// The event chat's room, open to a host who has joined it.
class _Room extends EventChatController {
  @override
  Future<EventChatState> build(String eventId) async => EventChatState(
    uid: HostOperationsFixtures.hostUid,
    access: EventChatAccess(
      eventId: eventId,
      title: 'Harbor quiz and late supper',
      organizerId: _organizer.id,
      roomStatus: 'open',
      roomRevision: 1,
      membershipStatus: 'joined',
      membershipRevision: 1,
      canManage: true,
      canJoin: true,
      canReadMessages: true,
      canPostMessages: true,
      profileClaimRequired: false,
      termsVersion: 'event-chat-v1',
    ),
    messages: const [],
    typing: const [],
    nextBeforeSequence: null,
    receivedAt: DateTime(2026, 10, 27, 16),
    serverTimeMillis: DateTime(2026, 10, 27, 16).millisecondsSinceEpoch,
  );

  @override
  void setForeground(bool value) {}

  @override
  void draftChanged(bool hasText) {}
}

const _conversation = HostConversationState(
  status: HostConversationStatus.ready,
  routes: [
    HostConversationRoute(
      key: 'whatsapp:quiz-guest',
      channel: HostConversationChannel.whatsapp,
      sourceId: 'quiz-guest',
      available: true,
    ),
  ],
);

String _thread(String id) =>
    '${Routes.hostInboxScreen.path}?organizerId=${_organizer.id}&threadId=$id';

/// Every way the Host app opens a conversation on a phone, and what the host
/// writes with there.
final _threads =
    <String, ({String location, List<Object> overrides, Finder writes})>{
      'an event chat': (
        location: Routes.eventChatScreen.path.replaceFirst(':eventId', 'quiz'),
        overrides: [
          eventChatControllerProvider('quiz').overrideWith(_Room.new),
        ],
        writes: find.byType(CatchComposerInput),
      ),
      "a person's conversation": (
        location: _thread('quiz-guest'),
        overrides: [
          hostConversationControllerProvider(
            HostConversationRequest(
              organizerId: _organizer.id,
              selection: 'quiz-guest',
            ),
          ).overrideWithValue(_conversation),
        ],
        writes: find.byType(CatchComposerInput),
      ),
      'a group thread': (
        location: _thread(groupThreads.first.id),
        overrides: const [],
        writes: find.text('Write a message'),
      ),
    };

void main() {
  for (final MapEntry(key: name, value: thread) in _threads.entries) {
    testWidgets('$name keeps its composer in reach, with no tab bar', (
      tester,
    ) async {
      await _pumpHost(
        tester,
        location: thread.location,
        overrides: thread.overrides,
      );
      expect(_tabBar, findsNothing);
      expect(find.byType(CatchTopBar), findsOneWidget);
      expect(thread.writes.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(thread.writes).bottom,
        lessThanOrEqualTo(_phone.height),
      );

      await tester.tap(findByTooltip('Back'));
      await _settleFrameByFrame(tester);
      expect(thread.writes, findsNothing);
      expect(_tabBar, findsOneWidget);
    }, variant: _platforms);
  }

  testWidgets('the create flow has its dock and no tab bar', (tester) async {
    final router = await _pumpHost(
      tester,
      location: Routes.hostEventsScreen.path,
    );
    expect(_tabBar, findsOneWidget);

    unawaited(
      router.pushNamed(
        Routes.hostCreateEventScreen.name,
        pathParameters: {'organizerId': _organizer.id},
        extra: HostCreateEventRouteArguments(initialOrganizer: _organizer),
      ),
    );
    await _settleFrameByFrame(tester);
    expect(find.byKey(const ValueKey('create-step-basics')), findsOneWidget);
    _expectDockInPlaceOfTabs(tester);

    await tester.tap(findByTooltip('Close'));
    await _settleFrameByFrame(tester);
    expect(find.byType(CreateRouteScreen), findsNothing);
    expect(_tabBar, findsOneWidget);
  }, variant: _platforms);

  testWidgets('a saved group has its dock and no tab bar', (tester) async {
    final router = await _pumpHost(
      tester,
      location: Routes.hostAudienceScreen.path,
    );
    expect(find.byType(HostPeopleScreen), findsOneWidget);
    expect(_tabBar, findsOneWidget);

    unawaited(
      router.pushNamed(
        Routes.hostSavedAudienceDetailScreen.name,
        pathParameters: {'audienceId': 'trivia'},
        queryParameters: {'organizerId': _organizer.id},
      ),
    );
    await _settleFrameByFrame(tester);
    expect(find.byType(HostSavedGroupScreen), findsOneWidget);
    _expectDockInPlaceOfTabs(tester);

    router.pop();
    await _settleFrameByFrame(tester);
    expect(find.byType(HostSavedGroupScreen), findsNothing);
    expect(_tabBar, findsOneWidget);
  }, variant: _platforms);

  testWidgets('a link straight to a saved group has no tab bar either', (
    tester,
  ) async {
    await _pumpHost(tester, location: _savedGroup);
    _expectDockInPlaceOfTabs(tester);
  });

  testWidgets('the rail stays beside a saved group', (tester) async {
    await _pumpHost(tester, location: _savedGroup, size: const Size(700, 900));
    expect(find.byKey(const ValueKey('catch_tab_bar.rail')), findsOneWidget);
    expect(_dockShown(tester), isTrue);
  });
}
