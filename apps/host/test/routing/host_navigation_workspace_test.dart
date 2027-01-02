import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/people/host_audience_view.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (destination, view) in [
    (Routes.hostFormResponseDetailScreen, HostAudienceView.responses),
    (Routes.hostApplicationDetailScreen, HostAudienceView.responses),
    (Routes.hostFormTemplatesScreen, HostAudienceView.forms),
    (Routes.hostCreateSavedAudienceScreen, HostAudienceView.audiences),
    (Routes.hostAddCustomerScreen, HostAudienceView.people),
  ]) {
    for (final width in [390.0, 1400.0]) {
      testWidgets(
        '${destination.name} preserves ${view.name} through the real shell at $width',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 900);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final productionShell =
              hostWorkspaceRouteGraph(
                    AppAnalytics(),
                  ).branches[HostWorkspaceRoot.people.index].routes.first
                  as ShellRoute;
          final route = productionShell.routes
              .whereType<HostWorkspaceDestination>()
              .singleWhere((route) => route.name == destination.name);
          final router = GoRouter(
            initialLocation:
                '/host/audience?view=${view.name}&organizerId=organizer',
            routes: [
              ShellRoute(
                builder: productionShell.builder,
                routes: [
                  productionShell.routes.first,
                  // Keep the production shell and route identity; isolate data loading.
                  HostWorkspaceDestination(
                    root: route.root,
                    audienceView: route.audienceView,
                    path: route.path,
                    name: route.name,
                    builder: (_, _) =>
                        const Material(child: Text('Response detail')),
                  ),
                ],
              ),
            ],
          );
          addTearDown(router.dispose);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                uidProvider.overrideWith((ref) => Stream.value(null)),
              ],
              child: MaterialApp.router(
                theme: AppTheme.light,
                routerConfig: router,
              ),
            ),
          );
          await pumpFeatureUi(tester);
          final parameters = {
            for (final match in RegExp(r':(\w+)').allMatches(route.path))
              match.group(1)!: 'record',
          };
          final detailResult = router.pushNamed<void>(
            destination.name,
            pathParameters: parameters,
            queryParameters: const {
              'organizerId': 'organizer',
              '_responseFormId': 'form',
            },
          );
          await pumpFeatureUi(tester);
          // Beside the page on a wide screen, under it on a phone; one either
          // way, on the view it was left on.
          expect(
            find.byType(HostWorkspaceIndexScreen),
            width == 390 ? findsNothing : findsOneWidget,
          );
          final index = tester
              .widgetList<HostWorkspaceIndexScreen>(
                find.byType(HostWorkspaceIndexScreen, skipOffstage: false),
              )
              .firstWhere((index) => index.uri.path == '/host/audience');
          expect(index.uri.queryParameters['view'], view.name);
          expect(
            find.byType(CatchNavigationViewport, skipOffstage: false),
            findsOneWidget,
          );
          expect(find.text('Response detail'), findsOneWidget);
          router.pop();
          await detailResult;
          await pumpFeatureUi(tester);
          expect(
            router.routeInformationProvider.value.uri.queryParameters['view'],
            view.name,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('navigator anchor does not mount a second production index', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HostWorkspaceRouteScope(
          navigatorRoot: true,
          panes: const [],
          onBack: () {},
          child: HostWorkspaceIndexScreen(
            root: Routes.hostEventsScreen,
            uri: Uri(path: Routes.hostEventsScreen.path),
          ),
        ),
      ),
    );
    // With no workspace around it a page never mounts an index: a second one
    // would also attempt to resolve its providers.
    expect(find.byType(CatchNavigationViewport), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'every Host named route belongs to one of the four workspace branches',
    () {
      final graph = hostWorkspaceRouteGraph(AppAnalytics());
      expect(graph.branches, hasLength(4));
      final names = <String>[];
      void visit(RouteBase route) {
        if (route is GoRoute) {
          expect(route.parentNavigatorKey, isNull, reason: route.name);
          if (route.name != null) names.add(route.name!);
          if (!HostWorkspaceRoot.values.any(
            (root) => root.indexes.any((index) => index.name == route.name),
          )) {
            expect(
              route,
              isA<HostWorkspaceDestination>(),
              reason:
                  'Every non-root Host destination requires workspace ancestry metadata: ${route.name ?? route.path}',
            );
          }
        }
        for (final child in route.routes) {
          visit(child);
        }
      }

      for (final (index, branch) in graph.branches.indexed) {
        final root = HostWorkspaceRoot.values[index];
        expect(branch.routes, hasLength(root.indexes.length));
        for (final (position, shell) in branch.routes.indexed) {
          expect(shell, isA<ShellRoute>());
          // Each workspace opens over its own index route.
          expect(
            (shell.routes.first as GoRoute).name,
            root.indexes[position].name,
          );
          visit(shell);
        }
      }
      expect(names.toSet(), {
        for (final route in Routes.values)
          if (route.audience == AppRouteAudience.host ||
              const {
                Routes.eventChatScreen,
                Routes.eventLocationMapScreen,
                Routes.eventProfileSharingScreen,
                Routes.eventChatParticipantsScreen,
                Routes.eventParticipantProfileScreen,
                Routes.publicProfileScreen,
                Routes.reviewReplyScreen,
              }.contains(route))
            route.name,
      });
      expect(names.length, names.toSet().length);
    },
  );

  test('People holds the audience and the inbox over their own indexes', () {
    final graph = hostWorkspaceRouteGraph(AppAnalytics());
    final people = graph.branches[HostWorkspaceRoot.people.index].routes
        .cast<ShellRoute>();
    final [audience, inbox] = people;
    List<HostWorkspaceDestination> destinations(ShellRoute shell) =>
        shell.routes.whereType<HostWorkspaceDestination>().toList();

    expect((audience.routes.first as GoRoute).path, '/host/audience');
    expect((inbox.routes.first as GoRoute).path, '/host/inbox');
    expect(destinations(audience), hasLength(38));
    expect(
      destinations(inbox).map((route) => route.name),
      unorderedEquals([
        Routes.hostNewMessageScreen.name,
        Routes.hostChatScreen.name,
      ]),
    );
    for (final route in [...destinations(audience), ...destinations(inbox)]) {
      expect(route.root, HostWorkspaceRoot.people, reason: route.name);
      expect(
        route.path.startsWith('/host/inbox'),
        route.index == Routes.hostInboxScreen,
        reason: route.name,
      );
    }
  });

  // People, Messages and Forms are one screen with its own panes, and
  // Requests holds its own queue panes in CatchPaneLayout; a form's
  // responses keep the directory's detail slot.
  for (final view in [HostAudienceView.responses]) {
    testWidgets(
      'Audience ${view.name} keeps its detail slot before data loads',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1400, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [uidProvider.overrideWith((ref) => Stream.value(null))],
            child: MaterialApp(
              theme: AppTheme.light,
              home: HostWorkspaceIndexScreen(
                root: Routes.hostAudienceScreen,
                uri: Uri(
                  path: Routes.hostAudienceScreen.path,
                  queryParameters: {'view': view.name, 'organizerId': 'org-1'},
                ),
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);
        final viewport = tester.widget<CatchNavigationViewport>(
          find.byType(CatchNavigationViewport),
        );
        expect(viewport.panes, hasLength(2), reason: view.name);
        expect(viewport.panes.last.id, 'placeholder');
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'all declared Host parents form complete acyclic paths in their own workspace',
    () {
      final graph = hostWorkspaceRouteGraph(AppAnalytics());
      final destinations = [
        for (final branch in graph.branches)
          for (final shell in branch.routes)
            ...shell.routes.whereType<HostWorkspaceDestination>(),
      ];
      final router = GoRouter(
        routes: [GoRoute(path: '/', builder: (_, _) => const SizedBox())],
      );
      addTearDown(router.dispose);
      for (final route in destinations) {
        final state = GoRouterState(
          router.configuration,
          uri: Uri(path: route.path),
          matchedLocation: route.path,
          name: route.name,
          path: route.path,
          fullPath: route.path,
          pathParameters: const {},
          pageKey: ValueKey(route.name ?? route.path),
        );
        final ancestry = hostWorkspaceAncestors(destinations, route, state);
        expect(
          ancestry.every(
            (parent) =>
                parent.root == route.root && parent.index == route.index,
          ),
          isTrue,
          reason: route.name,
        );
        if (route.parent != null) {
          expect(ancestry.last.name, route.parent!.name, reason: route.name);
        }
      }
      HostWorkspaceDestination destination(Routes route) =>
          destinations.singleWhere((d) => d.name == route.name);
      final rooms = destination(Routes.hostWorkHotelRoomsScreen);
      final state = GoRouterState(
        router.configuration,
        uri: Uri(path: rooms.path),
        matchedLocation: rooms.path,
        name: rooms.name,
        path: rooms.path,
        fullPath: rooms.path,
        pathParameters: const {},
        pageKey: const ValueKey('rooms'),
      );
      expect(
        hostWorkspaceAncestors(destinations, rooms, state).map((r) => r.name),
        [
          Routes.hostWorkScreen.name,
          Routes.hostWorkProgramScreen.name,
          Routes.hostWorkHotelScreen.name,
        ],
      );
    },
  );

  testWidgets(
    'routed editor previews join the outer strip and never become compact destinations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final draft = TextEditingController();
      addTearDown(draft.dispose);
      final router = GoRouter(
        initialLocation: '/editor',
        routes: [
          ShellRoute(
            builder: (context, state, child) => HostWorkspaceRouteLayout(
              index: HostNavigationWorkspace(
                spec: HostDirectoryWorkspace<String>(
                  index: const Material(child: Text('Directory')),
                  selection: null,
                  detailBuilder: (_) => const SizedBox.shrink(),
                  unselected: const Text('Select'),
                ),
              ),
              navigator: child,
              ancestors: const [],
              selectedRoute: 'editor',
              selectedContentId: 'editor',
              onBack: () {},
            ),
            routes: [
              GoRoute(
                path: '/editor',
                builder: (_, _) => HostWorkspaceRouteBody(
                  id: 'editor',
                  builder: (_) => HostNavigationWorkspace(
                    spec: HostEditorWorkspace(
                      editor: Material(
                        child: TextField(
                          key: const ValueKey('editor-input'),
                          controller: draft,
                        ),
                      ),
                      preview: AnimatedBuilder(
                        animation: draft,
                        builder: (_, _) => Text('Preview: ${draft.text}'),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      );
      await pumpFeatureUi(tester);
      final physicalViewport = find.byWidgetPredicate(
        (widget) =>
            widget is CatchNavigationViewport && widget.panes.length > 1,
      );
      expect(physicalViewport, findsOneWidget);
      final viewport = tester.widget<CatchNavigationViewport>(physicalViewport);
      expect(viewport.panes.map((pane) => pane.id), [
        'index',
        'editor',
        'editor.preview',
      ]);
      await tester.enterText(
        find.byKey(const ValueKey('editor-input')),
        'Retained',
      );
      await pumpFeatureUi(tester);
      expect(find.text('Preview: Retained'), findsOneWidget);
      tester.view.physicalSize = const Size(390, 844);
      await pumpFeatureUi(tester);
      expect(find.byKey(const ValueKey('editor-input')), findsOneWidget);
      expect(find.text('Preview: Retained'), findsNothing);
      expect(draft.text, 'Retained');
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'legacy Audience submission links resolve to typed routes with the person parent',
    () {
      expect(
        hostAudienceRecordRedirect(
          Uri.parse('/host/audience?organizerId=o&contactId=c&responseId=r'),
        ),
        '/host/audience/responses/r?organizerId=o&_parentContactId=c',
      );
      expect(
        hostAudienceRecordRedirect(
          Uri.parse('/host/audience?organizerId=o&contactId=c&applicationId=a'),
        ),
        '/host/audience/applications/a?organizerId=o&_parentContactId=c',
      );
    },
  );

  test('the old Requests tab link opens Today with the requests queue', () {
    expect(
      hostAudienceRecordRedirect(
        Uri.parse('/host/audience?organizerId=o&view=requests'),
      ),
      '/host/today?organizerId=o&view=requests',
    );
    expect(
      hostAudienceRecordRedirect(Uri.parse('/host/audience?view=forms')),
      isNull,
    );
  });

  testWidgets(
    'a record stays under a screen it opens, not under its own page',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      Widget frame(int pages) => MaterialApp(
        theme: AppTheme.light,
        home: HostWorkspaceRouteLayout(
          index: const HostNavigationWorkspace(
            spec: HostTaskWorkspace(content: SizedBox.shrink()),
          ),
          navigator: Navigator(
            key: navigator,
            pages: [
              for (var page = 0; page < pages; page++)
                MaterialPage<void>(
                  key: ValueKey(page),
                  child: const HostWorkspaceRouteBody(
                    id: '/detail',
                    builder: _detailDraft,
                  ),
                ),
            ],
            onDidRemovePage: (_) {},
          ),
          ancestors: const [],
          selectedRoute: '/detail',
          onBack: () {},
        ),
      );
      final draft = find.byKey(
        const ValueKey('detail-draft'),
        skipOffstage: false,
      );
      await tester.pumpWidget(frame(1));
      await pumpFeatureUi(tester);
      await tester.enterText(draft, 'Typed before the map');
      final element = tester.element(draft);

      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Material(child: Text('Map')),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Map'), findsOneWidget);
      expect(tester.element(draft), same(element));
      navigator.currentState!.pop();
      await pumpFeatureUi(tester);
      expect(find.text('Typed before the map'), findsOneWidget);

      // The router can lay a second page of the same record over the first;
      // the one content moves to it, and back.
      await tester.pumpWidget(frame(2));
      await pumpFeatureUi(tester);
      expect(tester.element(draft), same(element));
      await tester.pumpWidget(frame(1));
      await pumpFeatureUi(tester);
      expect(tester.element(draft), same(element));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'routed panes keep index state, nested Back and push results across widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final draft = TextEditingController();
      addTearDown(draft.dispose);
      Widget index() => HostWorkspaceRouteBody.index(
        id: '/index',
        onBack: () {},
        builder: (_) => HostNavigationWorkspace(
          spec: HostTaskWorkspace(
            content: Material(
              child: TextField(
                key: const ValueKey('index-draft'),
                controller: draft,
              ),
            ),
          ),
        ),
      );
      final router = GoRouter(
        initialLocation: '/index',
        routes: [
          ShellRoute(
            builder: (context, state, child) => HostWorkspaceRouteLayout(
              index: index(),
              navigator: child,
              selectedRoute: state.uri.path == '/index' ? null : state.uri.path,
              ancestors: [
                if (state.uri.path == '/record')
                  const CatchWorkspacePane(
                    id: 'detail',
                    child: HostWorkspaceRouteBody(
                      id: '/detail',
                      builder: _detailDraft,
                    ),
                  ),
              ],
              onBack: () => context.canPop()
                  ? context.pop('saved')
                  : context.go('/index'),
            ),
            routes: [
              GoRoute(path: '/index', builder: (_, _) => index()),
              GoRoute(
                path: '/detail',
                builder: (_, _) => const HostWorkspaceRouteBody(
                  id: '/detail',
                  builder: _detailDraft,
                ),
              ),
              GoRoute(
                path: '/record',
                builder: (context, _) => HostWorkspaceRouteBody(
                  id: '/record',
                  builder: (context) => const Material(
                    child: Column(
                      children: [
                        Text('Record'),
                        CatchTopBar(
                          variant: CatchTopBarVariant.tool,
                          title: 'Record',
                          back: CatchTopBarBack(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      );
      await pumpFeatureUi(tester);
      expect(
        find.byKey(const ValueKey('index-draft'), skipOffstage: false),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('index-draft')),
        'Keep this draft',
      );
      final indexElement = tester.element(
        find.byKey(const ValueKey('index-draft')),
      );
      final detailResult = router.push<String>('/detail');
      await pumpFeatureUi(tester);
      expect(find.text('Detail'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('index-draft'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        tester.element(find.byKey(const ValueKey('index-draft'))),
        same(indexElement),
      );
      await tester.enterText(
        find.byKey(const ValueKey('detail-draft')),
        'A retained route draft',
      );
      final detailElement = tester.element(
        find.byKey(const ValueKey('detail-draft')),
      );
      final result = router.push<String>('/record');
      await pumpFeatureUi(tester);
      expect(
        tester.element(find.byKey(const ValueKey('detail-draft'))),
        same(detailElement),
      );
      expect(find.text('A retained route draft'), findsOneWidget);
      expect(find.text('Record'), findsNWidgets(2));
      tester.view.physicalSize = const Size(390, 844);
      await pumpFeatureUi(tester);
      expect(find.byKey(const ValueKey('index-draft')), findsNothing);
      expect(find.byKey(const ValueKey('detail-draft')), findsNothing);
      // On a phone both wait under the page, as the elements they were.
      for (final (key, element) in [
        ('index-draft', indexElement),
        ('detail-draft', detailElement),
      ]) {
        expect(
          tester.element(find.byKey(ValueKey(key), skipOffstage: false)),
          same(element),
        );
      }
      await tester.tap(findByTooltip('Back'));
      await pumpFeatureUi(tester);
      expect(await result, 'saved');
      expect(find.text('Detail'), findsOneWidget);
      expect(
        tester.element(find.byKey(const ValueKey('detail-draft'))),
        same(detailElement),
      );
      expect(find.text('A retained route draft'), findsOneWidget);
      router.pop('closed');
      await pumpFeatureUi(tester);
      expect(await detailResult, 'closed');
      expect(find.text('Keep this draft'), findsOneWidget);
      expect(
        tester.element(find.byKey(const ValueKey('index-draft'))),
        same(indexElement),
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _detailDraft(BuildContext context) => const _RouteDraft();

class _RouteDraft extends StatefulWidget {
  const _RouteDraft();
  @override
  State<_RouteDraft> createState() => _RouteDraftState();
}

class _RouteDraftState extends State<_RouteDraft> {
  final _draft = TextEditingController();
  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    child: Column(
      children: [
        const Text('Detail'),
        TextField(key: const ValueKey('detail-draft'), controller: _draft),
      ],
    ),
  );
}
