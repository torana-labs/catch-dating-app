import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_night_alerts_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_room_map_controller.dart';
import 'package:catch_host_app/live/live_scores_body.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live/live_captures.dart';
import '../support/live/live_fixtures.dart';

/// The live console's Now, Scores and Room switch in place on one screen,
/// with the view in the link's `liveView`; the door opens from the header.
void main() {
  final now = hostLiveCaptureNow;

  Future<({GoRouter router, List<String> guests})> pump(
    WidgetTester tester, {
    Size size = const Size(393, 1400),
    String location = '/live',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final guests = <String>[];
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/live',
          builder: (_, _) => HostLiveScreen(
            organizer: HostOperationsFixtures.primaryOrganizer,
            event: liveEvent,
            onBack: () {},
            onOpenGuests: () => guests.add('door'),
            now: now,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostLiveCaptureOverrides(),
          hostLiveRoomMapProvider(
            liveEvent,
          ).overrideWithValue(const CatchAsyncState.data(null)),
          hostLiveNightAlertsProvider(
            liveEvent,
            hostLiveAlertMinute(now),
          ).overrideWithValue(const HostLiveNightAlerts()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    return (router: router, guests: guests);
  }

  testWidgets('a switch rewrites liveView and keeps the one page', (
    tester,
  ) async {
    final app = await pump(tester);
    final screen = find.byType(HostLiveScreen);
    final before = tester.element(screen);
    expect(find.byType(HostLiveBody), findsOneWidget);

    await tester.tap(find.text('Scores'));
    await pumpUntilFound(tester, find.byType(HostLiveScoresBody));
    // The body slides on a phone; let Now leave the screen.
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));

    expect(
      app.router.routeInformationProvider.value.uri.queryParameters['liveView'],
      'scores',
    );
    expect(tester.element(screen), same(before));

    await tester.tap(find.text('Now'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    expect(
      app.router.routeInformationProvider.value.uri.queryParameters['liveView'],
      'now',
    );
    expect(tester.element(screen), same(before));
  });

  testWidgets('a liveView link opens on that view', (tester) async {
    await pump(tester, location: '/live?liveView=scores');
    expect(find.byType(HostLiveScoresBody), findsOneWidget);
  });

  testWidgets('the door opens from the header on every view', (tester) async {
    final app = await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('host-live-guests')));
    await tester.tap(find.text('Scores'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('host-live-guests')));
    expect(app.guests, ['door', 'door']);
  });

  for (final (width, size, expanded) in [
    (393.0, CatchWindowSize.compact, false),
    (720.0, CatchWindowSize.medium, false),
    (1180.0, CatchWindowSize.expanded, true),
  ]) {
    testWidgets('at $width wide the console lays out as ${size.name}', (
      tester,
    ) async {
      await pump(tester, size: Size(width, 900));
      final context = tester.element(find.byType(HostLiveBody));
      expect(CatchRootScope.sizeClassOf(context), size);
      // What needs the host stands beside the running step, or under it.
      final plan = tester.getTopLeft(find.text('The plan')).dx;
      expect(plan, expanded ? greaterThan(width / 2) : lessThan(width / 2));
      expect(find.text('Scores'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
