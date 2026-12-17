import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _View { list, map, stats }

const _scoped = RouteView<_View>(
  key: 'view',
  values: _View.values,
  home: _View.list,
  keeps: {'organizerId'},
);

const _alwaysWritten = RouteView<_View>(key: 'section', values: _View.values);

void main() {
  group('RouteView', () {
    test('parses known names and nothing else', () {
      expect(_scoped.parse('map'), _View.map);
      expect(_scoped.parse('nonsense'), isNull);
      expect(_scoped.parse(null), isNull);
      expect(_scoped.fromUri(Uri.parse('/x?view=stats')), _View.stats);
      expect(_scoped.fromUri(Uri.parse('/x?section=stats')), isNull);
    });

    test('a switch to home drops the key; others write it', () {
      final uri = Uri.parse('/events?organizerId=o1&view=map');
      expect(
        _scoped.switched(uri, _View.list).toString(),
        '/events?organizerId=o1',
      );
      expect(
        _scoped.switched(uri, _View.stats).toString(),
        '/events?organizerId=o1&view=stats',
      );
    });

    test('keeps only the keys it names, then adds what the switch sets', () {
      final uri = Uri.parse('/events?organizerId=o1&eventId=e1&section=guests');
      expect(
        _scoped
            .switched(uri, _View.map, also: {'filter': 'noReply'})
            .toString(),
        '/events?organizerId=o1&view=map&filter=noReply',
      );
    });

    test('with no home or keeps, writes every switch and keeps the link', () {
      final uri = Uri.parse('/form?formId=f1');
      expect(
        _alwaysWritten.switched(uri, _View.list).toString(),
        '/form?formId=f1&section=list',
      );
    });
  });

  group('switchRouteView', () {
    late GoRouter router;

    Widget switcher(RouteView<_View> routeView) => Builder(
      builder: (context) => Column(
        children: [
          Text('on ${routeViewOf(context, routeView)?.name ?? 'none'}'),
          for (final view in _View.values)
            TextButton(
              onPressed: () => switchRouteView(context, routeView, view),
              child: Text(view.name),
            ),
          TextButton(
            onPressed: () => context.push('/detail?formId=f1'),
            child: const Text('push'),
          ),
        ],
      ),
    );

    Future<void> pump(WidgetTester tester, String location) async {
      router = GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: '/list',
            builder: (_, _) => Scaffold(body: switcher(_scoped)),
          ),
          GoRoute(
            path: '/detail',
            builder: (_, _) => Scaffold(body: switcher(_alwaysWritten)),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await pumpRoute(tester);
    }

    String location() =>
        router.routerDelegate.currentConfiguration.uri.toString();

    testWidgets('goes to the new link on a page the route table builds', (
      tester,
    ) async {
      await pump(tester, '/list?organizerId=o1&eventId=e1');
      await tester.tap(find.text('map'));
      await pumpRoute(tester);
      expect(location(), '/list?organizerId=o1&view=map');
      expect(find.text('on map'), findsOneWidget);
    });

    testWidgets('replaces a pushed page in place and keeps the stack', (
      tester,
    ) async {
      await pump(tester, '/list');
      await tester.tap(find.text('push'));
      await pumpRoute(tester);
      await tester.tap(find.text('stats'));
      await pumpRoute(tester);

      final top = router.routerDelegate.currentConfiguration.lastOrNull;
      expect(top, isA<ImperativeRouteMatch>());
      expect(
        (top! as ImperativeRouteMatch).matches.uri.toString(),
        '/detail?formId=f1&section=stats',
      );
      expect(router.canPop(), isTrue);
      expect(find.text('on stats'), findsOneWidget);

      router.pop();
      await pumpRoute(tester);
      expect(location(), '/list');
    });

    testWidgets('changes nothing and says so without a router', (tester) async {
      late bool switched;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  switched = switchRouteView(context, _scoped, _View.map),
              child: const Text('map'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('map'));
      expect(switched, isFalse);
    });
  });
}
