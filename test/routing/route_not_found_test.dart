import 'package:catch_dating_app/pages/frame/routing/route_not_found_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final isHostApp in [false, true]) {
    final home = isHostApp
        ? Routes.hostTodayScreen.path
        : Routes.dashboardScreen.path;

    testWidgets('an unknown link in the ${isHostApp ? 'Host' : 'guest'} app '
        'offers its home', (tester) async {
      final router = GoRouter(
        initialLocation: '/no-such-page',
        errorBuilder: (context, state) =>
            RouteNotFoundScreen(isHostApp: isHostApp),
        routes: [GoRoute(path: home, builder: (_, _) => const Text('home'))],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await pumpRoute(tester);

      expect(find.text('This page isn’t here'), findsOneWidget);

      await tester.tap(find.text('Go home'));
      await pumpRoute(tester);

      expect(router.routeInformationProvider.value.uri.path, home);
      expect(find.text('home'), findsOneWidget);
      expect(find.text('This page isn’t here'), findsNothing);
    });
  }
}
