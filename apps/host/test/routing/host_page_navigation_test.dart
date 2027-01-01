import 'dart:async';

import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_host_app/routing/shell/host_shell_screen.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/people/people_captures.dart';
import '../ui_captures/shared/host_routed_shell_capture.dart';

/// Opens every page from every tab of the real Host router and closes it
/// again, on a phone. A page that jumps into place, hides the tab before it has
/// covered it, closes to somewhere else or cannot be closed fails here.
///
/// The server never answers, so most pages are still loading: a page has to
/// open and close before its data arrives too.
const _tabs = <(Routes, Type)>[
  (Routes.hostTodayScreen, HostTodayScreen),
  (Routes.hostEventsScreen, HostEventsTabScreen),
  (Routes.hostAudienceScreen, HostPeopleScreen),
  (Routes.hostOrganizerScreen, OrganizerScreen),
];

final _organizer = HostOperationsFixtures.primaryOrganizer;
final _event = HostOperationsFixtures.eventsByOrganizer[_organizer.id]!.first;

typedef _Page = ({String name, String location, Object? extra});

/// Every destination of the route graph, so a new one is covered as it is
/// added, and the pages a route opens by query.
List<_Page> _pages() {
  final values = {'organizerId': _organizer.id, 'eventId': _event.id};
  _Page page(Routes route, Map<String, String> query) => (
    name: '${route.name} ${query.values.join(' ')}',
    location: Uri(
      path: _path(route.path, values),
      queryParameters: {'organizerId': _organizer.id, ...query},
    ).toString(),
    extra: null,
  );
  return [
    for (final branch in hostWorkspaceRouteGraph(AppAnalytics()).branches)
      for (final shell in branch.routes)
        for (final route in shell.routes.whereType<HostWorkspaceDestination>())
          // An old address only sends people on, and a place is not a page.
          if (route.redirect == null &&
              !hostPlaces.any((place) => place.name == route.name))
            (
              name: route.name!,
              location: Uri(
                path: _path(route.path, values),
                queryParameters: {'organizerId': _organizer.id},
              ).toString(),
              extra: route.name == Routes.hostCreateEventScreen.name
                  ? HostCreateEventRouteArguments(initialOrganizer: _organizer)
                  : null,
            ),
    for (final tab in const [
      'page',
      'notes',
      'journey',
      'insights',
      'agents',
      'webAddress',
      'settings',
      'help',
    ])
      page(Routes.hostOrganizerScreen, {'tab': tab}),
    page(Routes.hostOrganizerScreen, {'tab': 'agents', 'agentId': 'fixture'}),
    page(Routes.hostOrganizerScreen, {'editField': 'cancellationPolicyId'}),
    page(Routes.hostAudienceScreen, {'view': 'responses', 'formId': 'fixture'}),
    page(Routes.hostInboxScreen, {'threadId': 'fixture', 'scope': 'general'}),
    page(Routes.hostInboxScreen, {
      'workspace': 'campaigns',
      'compose': 'choose',
    }),
    page(Routes.hostInboxScreen, {
      'workspace': 'campaigns',
      'campaignId': 'fixture',
    }),
    page(Routes.hostInboxScreen, {'workspace': 'campaigns'}),
    page(Routes.hostInboxScreen, {'eventId': _event.id}),
    for (final view in HostProgramPage.values)
      page(Routes.hostProgramWorkspaceScreen, {
        'view': view.name,
        'id': 'fixture',
      }),
  ];
}

String _path(String path, Map<String, String> values) => path.replaceAllMapped(
  RegExp(r':(\w+)'),
  (match) => values[match[1]] ?? 'fixture',
);

void main() {
  for (final (tab, screen) in _tabs) {
    testWidgets('every page opens over ${tab.name} and closes to it', (
      tester,
    ) async {
      final router = await _pumpHost(tester, tab);
      final home = router.state.uri.toString();
      final under = tester.element(find.byType(screen));
      final failures = <String>[];
      void check(bool ok, _Page page, String problem) {
        if (!ok) failures.add('${page.name}: $problem');
      }

      for (final page in _pages()) {
        unawaited(router.push<void>(page.location, extra: page.extra));
        await tester.pump();
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
        check(_sliding(tester), page, 'did not slide in');
        check(
          find.byType(screen).evaluate().contains(under),
          page,
          'hid the tab before covering it',
        );
        await _settle(tester);
        if (tester.takeException() case final error?) {
          failures.add('${page.name}: threw ${'$error'.split('\n').first}');
        }

        final close = _close();
        if (close == null) {
          failures.add('${page.name}: has no way to close');
          router.pop();
        } else {
          await tester.tap(close);
        }
        await _settle(tester);
        check(
          router.state.uri.toString() == home,
          page,
          'closed to ${router.state.uri}',
        );
        check(
          find.byType(screen).evaluate().singleOrNull == under,
          page,
          'did not return to the same tab',
        );
        if (router.state.uri.toString() != home) {
          router.go(home);
          await _settle(tester);
        }
      }
      expect(failures, isEmpty, reason: failures.join('\n'));

      // Data a closed page keeps for a while.
      await tester.pumpWidget(const SizedBox());
      await pumpFeatureUiFor(tester, const Duration(minutes: 5));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('a page a link opened closes to its parent', (tester) async {
    final router = await _pumpHost(tester, Routes.hostTodayScreen);
    final failures = <String>[];
    for (final page in _pages()) {
      router.go(page.location, extra: page.extra);
      await _settle(tester);
      final opened = router.state.uri.toString();
      final close = _close();
      if (close == null) {
        failures.add('${page.name}: has no way to close');
        continue;
      }
      await tester.tap(close);
      await _settle(tester);
      if (tester.takeException() case final error?) {
        failures.add('${page.name}: threw ${'$error'.split('\n').first}');
      }
      if (router.state.uri.toString() == opened) {
        failures.add('${page.name}: did not close');
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));

    await tester.pumpWidget(const SizedBox());
    await pumpFeatureUiFor(tester, const Duration(minutes: 5));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

/// Whether a page is on its way in from the right.
bool _sliding(WidgetTester tester) => find
    .byType(HostWorkspaceRouteBody)
    .evaluate()
    .map((page) => page.renderObject! as RenderBox)
    .any((page) => page.localToGlobal(Offset.zero).dx > 0);

/// Long enough for a page to slide in or out; a page still loading never stops
/// scheduling frames.
Future<void> _settle(WidgetTester tester) async {
  for (var frame = 0; frame < 4; frame += 1) {
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 200));
  }
}

/// The top page's Back or X, which leads its bar or its pane's heading.
Finder? _close() {
  final bars = find.byWidgetPredicate(
    (widget) => switch (widget) {
      CatchTopBar(:final back, :final variant) =>
        back != null || variant == CatchTopBarVariant.moment,
      CatchPaneHeader(:final back) => back != null,
      _ => false,
    },
  );
  final closes = [
    for (final bar in bars.evaluate())
      ?find
          .descendant(
            of: find.byElementPredicate((element) => element == bar),
            matching: find.byType(CatchIconAction),
          )
          .evaluate()
          .firstOrNull,
  ];
  final close =
      closes.lastOrNull ??
      find.byType(CatchErrorBackButton).evaluate().lastOrNull;
  return close == null
      ? null
      : find.byElementPredicate((element) => element == close);
}

Future<GoRouter> _pumpHost(
  WidgetTester tester,
  Routes tab, {
  Size size = const Size(402, 874),
}) async {
  SharedPreferences.setMockInitialValues({});
  AppConfig.configureEntrypointRole(AppRole.host);
  addTearDown(AppConfig.resetEntrypointRoleOverrideForTesting);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
        ...hostOperationsProviderOverrides(),
        ...hostPeopleCaptureOverrides(),
        createEventDraftControllerProvider.overrideWith(_Drafts.new),
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: HostOperationsFixtures.hostUid),
          ),
        ),
        firebaseFirestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
        firebaseFunctionsProvider.overrideWithValue(_Functions()),
        initialAppLocationProvider.overrideWith((ref) => tab.path),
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
  await _settle(tester);
  return GoRouter.of(tester.element(find.byType(HostShellScreen)));
}

/// The server never answers: a page waiting for it must still close.
class _Functions extends Fake implements FirebaseFunctions {
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable();
}

class _Callable extends Fake implements HttpsCallable {
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) =>
      Completer<HttpsCallableResult<T>>().future;
}

class _Drafts extends CreateEventDraftController {
  @override
  Future<EventDraft?> saveDraft(EventDraft draft) async => draft;
  @override
  Future<void> deleteDraft({
    required String organizerId,
    required String draftId,
  }) async {}
}
