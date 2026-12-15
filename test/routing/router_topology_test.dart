import 'package:catch_test_support/router_topology.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// How the router topology snapshots flatten a route tree. The per-app
// snapshots are router_topology_consumer_test.dart and
// router_topology_host_test.dart.
void main() {
  test('the topology names each route, its full path, its parent and the '
      'shell branch that holds it', () {
    Widget page(BuildContext context, GoRouterState state) =>
        const SizedBox.shrink();
    final routes = <RouteBase>[
      GoRoute(
        path: '/',
        name: 'home',
        builder: page,
        routes: [GoRoute(path: 'detail/:id', name: 'detail', builder: page)],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => shell,
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/today', name: 'today', builder: page)],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/people',
                redirect: (context, state) => '/today',
                routes: [GoRoute(path: 'inbox', name: 'inbox', builder: page)],
              ),
            ],
          ),
        ],
      ),
    ];
    expect(flattenRouteTopology(routes), [
      {'name': 'home', 'path': '/', 'parent': null, 'shell': null},
      {'name': 'detail', 'path': '/detail/:id', 'parent': '/', 'shell': null},
      {
        'name': 'today',
        'path': '/today',
        'parent': null,
        'shell': 'stateful shell 0, branch 0',
      },
      {
        'name': null,
        'path': '/people',
        'parent': null,
        'shell': 'stateful shell 0, branch 1',
      },
      {
        'name': 'inbox',
        'path': '/people/inbox',
        'parent': '/people',
        'shell': 'stateful shell 0, branch 1',
      },
    ]);
    expect(
      encodeRouteTopology(flattenRouteTopology(routes.reversed.toList())),
      isNot(encodeRouteTopology(flattenRouteTopology(routes))),
      reason: 'go_router matches in order, so order is topology',
    );
  });
}
