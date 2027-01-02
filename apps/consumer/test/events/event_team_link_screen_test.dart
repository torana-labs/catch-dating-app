import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/events/event_team_link_screen.dart';
import 'package:catch_consumer_app/events/event_team_link_view_model.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a link that does not load is a page with a way on', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/link',
      routes: [
        GoRoute(
          path: '/link',
          builder: (_, _) =>
              const EventTeamLinkScreen(eventId: 'event-1', entryId: 'entry-1'),
        ),
        GoRoute(
          path: Routes.dashboardScreen.path,
          builder: (_, _) => const Text('home'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWithValue(const AsyncData<String?>(null)),
          eventTeamLinkProvider(
            'event-1',
          ).overrideWith((ref) async => throw StateError('event failed')),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Go home'));
    await pumpFeatureUi(tester);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a link opens in the shape of the event page', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData<String?>(null)),
          eventTeamLinkProvider(
            'event-1',
          ).overrideWith((ref) => Completer<Event?>().future),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EventTeamLinkScreen(eventId: 'event-1', entryId: 'e'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(EventDetailLoadingBody), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
