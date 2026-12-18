import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programmes/planner/programme_guests_body.dart';
import 'package:catch_host_app/programmes/planner/programme_guests_desktop_body.dart';
import 'package:catch_host_app/programmes/planner/programme_reports_state.dart';
import 'package:catch_host_app/programmes/planner/programme_routes.dart';
import 'package:catch_host_app/programmes/planner/programme_team_controller.dart';
import 'package:catch_host_app/programmes/planner/programme_travel_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/hosts/programmes/planner_captures.dart';
import '../../../support/hosts/programmes/planner_fixtures.dart';

/// The programme's four views switch in place on the workspace route, and
/// the old Guests and Team routes land on their view.
void main() {
  setUpAll(loadCatchTestFonts);
  final screen = find.byKey(const ValueKey<String>('host-programme-screen'));

  Future<GoRouter> mount(
    WidgetTester tester, {
    required String location,
    double width = 393,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: Routes.hostProgramWorkspaceScreen.path,
          name: Routes.hostProgramWorkspaceScreen.name,
          builder: (_, state) => hostProgrammeScreenForUri(
            state.pathParameters['programId']!,
            state.uri,
          ),
        ),
        GoRoute(
          path: Routes.hostProgramGuestsScreen.path,
          name: Routes.hostProgramGuestsScreen.name,
          redirect: (_, state) =>
              hostProgrammeViewRedirect(state, HostProgrammeView.guests),
        ),
        GoRoute(
          path: Routes.hostProgramTeamScreen.path,
          name: Routes.hostProgramTeamScreen.name,
          redirect: (_, state) =>
              hostProgrammeViewRedirect(state, HostProgrammeView.team),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...plannerCaptureOverrides(),
          hostProgrammeTeamControllerProvider(
            plannerProgramId,
          ).overrideWithValue(
            HostProgrammeReport<ProgramStaffList>(programme: plannerState),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpUntilFound(tester, screen);
    return router;
  }

  Uri location(GoRouter router) =>
      router.routerDelegate.currentConfiguration.uri;

  testWidgets('the old Guests route opens Guests with its filter', (
    tester,
  ) async {
    final router = await mount(
      tester,
      location: '/host/programs/$plannerProgramId/guests?filter=noReply',
    );
    expect(location(router).path, '/host/programs/$plannerProgramId');
    expect(location(router).queryParameters, {
      'filter': 'noReply',
      'view': 'guests',
    });
    expect(find.byType(HostProgrammeGuestsBody), findsOneWidget);
  });

  testWidgets('the old Team route opens Team', (tester) async {
    final router = await mount(
      tester,
      location: '/host/programs/$plannerProgramId/team',
    );
    expect(location(router).queryParameters, {'view': 'team'});
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey<String>('host-programme-team-invite')),
    );
  });

  testWidgets('a switch rewrites the view and keeps the one page', (
    tester,
  ) async {
    final router = await mount(
      tester,
      location: '/host/programs/$plannerProgramId',
    );
    final element = tester.element(screen);
    await tester.tap(find.text('Travel'));
    await pumpUntilFound(tester, find.byType(HostProgrammeTravelBody));
    expect(location(router).queryParameters, {'view': 'travel'});
    expect(find.byType(HostProgrammeTravelBody), findsOneWidget);
    // The same screen, not a new page over it.
    expect(tester.element(screen), same(element));
    expect(router.routerDelegate.currentConfiguration.matches, hasLength(1));
    await tester.tap(find.text('Schedule'));
    await pumpFeatureUi(tester);
    expect(location(router).queryParameters, isEmpty);
  });

  for (final (width, desktop) in [
    (393.0, false),
    (720.0, false),
    (1180.0, true),
  ]) {
    testWidgets('Guests at $width wide lays out for the window', (
      tester,
    ) async {
      await mount(
        tester,
        location: '/host/programs/$plannerProgramId?view=guests',
        width: width,
      );
      expect(
        find.byType(HostProgrammeGuestsDesktopBody),
        desktop ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(HostProgrammeGuestsBody),
        desktop ? findsNothing : findsOneWidget,
      );
      // The wide grid's actions move into the header: Add guests as the
      // bar's button, the rest in its More menu.
      expect(
        find.descendant(
          of: find.byType(CatchTopBar),
          matching: find.byKey(
            const ValueKey<String>('host-programme-guests-import'),
          ),
        ),
        desktop ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
