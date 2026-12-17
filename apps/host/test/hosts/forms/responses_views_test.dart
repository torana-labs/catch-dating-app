import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One form's answers switch between Responses and Results in place: the
/// link's `section` names the view, a switch rewrites it on the same page,
/// and Edit questions opens the form builder.
void main() {
  const organizerId = 'org-1';
  const formId = 'form-1';
  const responses = '/forms/$formId?organizerId=$organizerId&view=responses';
  const results = '/forms/$formId/analytics?organizerId=$organizerId';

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
          path: '/forms/:formId',
          name: Routes.hostFormBuilderScreen.name,
          builder: (_, state) =>
              state.uri.queryParameters['view'] == 'questions'
              // The form builder's questions; a stand-in names it.
              ? const Text('opened questions')
              : HostResponsesScreen(
                  organizerId: organizerId,
                  formId: state.pathParameters['formId'],
                ),
        ),
        GoRoute(
          path: '/forms/:formId/analytics',
          name: Routes.hostFormAnalyticsScreen.name,
          builder: (_, state) => HostResponsesScreen(
            organizerId: organizerId,
            formId: state.pathParameters['formId'],
            initialView: HostResponsesView.results,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          hostFormEditorControllerProvider(
            organizerId,
            formId,
          ).overrideWith(_PendingEditor.new),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    return router;
  }

  final screen = find.byType(HostResponsesScreen);
  // The header's title reads Responses too until the form arrives.
  Finder view(String label) => find.descendant(
    of: find.byKey(const ValueKey<String>('catch_view_screen.switcher')),
    matching: find.text(label),
  );
  String? sectionOf(GoRouter router) =>
      router.routerDelegate.currentConfiguration.uri.queryParameters['section'];

  testWidgets('a switch rewrites the section on the same page and back', (
    tester,
  ) async {
    final router = await mount(tester, location: responses);
    expect(find.byType(HostResponsesBody), findsOneWidget);
    final before = tester.element(screen);

    await tester.tap(view('Results'));
    await pumpUntilFound(tester, find.byType(HostResponsesResultsBody));
    expect(sectionOf(router), 'results');
    expect(router.canPop(), isFalse);
    expect(identical(tester.element(screen), before), isTrue);
    // The form route's own view stays on the link.
    expect(
      router.routerDelegate.currentConfiguration.uri.queryParameters['view'],
      'responses',
    );

    await tester.tap(view('Responses'));
    await tester.pump();
    expect(sectionOf(router), 'responses');
    expect(find.byType(HostResponsesBody), findsOneWidget);
    expect(identical(tester.element(screen), before), isTrue);
  });

  testWidgets('a link naming Results opens on Results', (tester) async {
    await mount(tester, location: '$responses&section=results');
    expect(find.byType(HostResponsesResultsBody), findsOneWidget);
    expect(find.byType(HostResponsesBody), findsNothing);
  });

  testWidgets('the results link opens on Results and switches back', (
    tester,
  ) async {
    final router = await mount(tester, location: results);
    expect(find.byType(HostResponsesResultsBody), findsOneWidget);

    await tester.tap(view('Responses'));
    await pumpUntilFound(tester, find.byType(HostResponsesBody));
    expect(sectionOf(router), 'responses');
    expect(router.canPop(), isFalse);
  });

  testWidgets('Edit questions opens the form builder', (tester) async {
    final router = await mount(tester, location: responses);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-responses-edit-questions')),
    );
    await pumpUntilFound(tester, find.text('opened questions'));
    expect(router.canPop(), isTrue);
  });

  for (final (width, size) in [
    (393.0, CatchWindowSize.compact),
    (720.0, CatchWindowSize.medium),
    (1180.0, CatchWindowSize.expanded),
  ]) {
    testWidgets('at $width wide both views lay out for the window', (
      tester,
    ) async {
      await mount(tester, location: responses, width: width);
      // The view screen sits under the screen's root, so its layout comes
      // from the window, not the compact fallback.
      expect(
        CatchRootScope.sizeClassOf(
          tester.element(find.byType(CatchViewScreen<HostResponsesView>)),
        ),
        size,
      );
      expect(find.byType(HostResponsesBody), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(view('Results'));
      await pumpUntilFound(tester, find.byType(HostResponsesResultsBody));
      expect(tester.takeException(), isNull);
    });
  }
}

/// The form never arrives, so the list waits on it and Results has no
/// published version to count.
class _PendingEditor extends HostFormEditorController {
  @override
  Future<HostFormEditorState> build(String organizerId, String formId) =>
      Completer<HostFormEditorState>().future;
}
