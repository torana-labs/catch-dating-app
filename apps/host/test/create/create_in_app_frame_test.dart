import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_screen.dart';
import 'package:catch_host_app/events/location_picker_screen.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/create/create_live_screen_support.dart';

/// The create screen inside the app's own page frame, which owns the page a
/// picker opens over. A bare screen in a test never meets it.
Widget _frame(Widget page) => HostWorkspaceRouteLayout(
  index: const HostNavigationWorkspace(
    spec: HostTaskWorkspace(content: SizedBox.shrink()),
  ),
  navigator: Navigator(
    pages: [
      MaterialPage<void>(
        child: HostWorkspaceRouteBody(id: 'create', builder: (_) => page),
      ),
    ],
    onDidRemovePage: (_) {},
  ),
  ancestors: const [],
  selectedRoute: 'create',
  onBack: () {},
);

void main() {
  setUpAll(loadCatchTestFonts);

  Finder step(CreateStep step) =>
      find.byKey(ValueKey<String>('create-step-${step.name}'));

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(CatchButton, 'Next'));
    await pumpFeatureUi(tester);
  }

  testWidgets('picking a place keeps the form and goes on to Tickets', (
    tester,
  ) async {
    await CreateScreenHarness().pump(tester, frame: _frame);
    await next(tester);
    expect(step(CreateStep.when), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('create-directions')),
        matching: find.byType(EditableText),
      ),
      'Blue door by the quay',
    );
    final form = tester.state(find.byType(CreateScreen));

    await tester.tap(find.byKey(const ValueKey('create-place')));
    await pumpFeatureUi(tester);
    Navigator.of(tester.element(find.byType(LocationPickerScreen))).pop(
      const LocationPickerResult(
        coordinate: LocationCoordinate(19.0596, 72.8295),
        name: 'Harbour Room',
        address: '4 Quay Road',
        placeId: 'place-1',
      ),
    );
    await pumpFeatureUi(tester);

    expect(tester.state(find.byType(CreateScreen)), same(form));
    expect(step(CreateStep.when), findsOneWidget);
    expect(find.textContaining('Harbour Room'), findsWidgets);
    expect(find.text('Blue door by the quay'), findsOneWidget);
    await next(tester);
    expect(step(CreateStep.tickets), findsOneWidget);
    // This draft was opened again, so Back leads to what is left of it.
    await tester.tap(findByTooltip('Back'));
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey('create-left-basics')));
    await pumpFeatureUi(tester);
    expect(step(CreateStep.basics), findsOneWidget);
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
  });

  testWidgets('a longer event picks its end date on the app calendar', (
    tester,
  ) async {
    await CreateScreenHarness().pump(tester, frame: _frame);
    await next(tester);
    final endDate = find.byKey(const ValueKey('create-end-date'));
    final sheet = find.byKey(const ValueKey('create-calendar-sheet'));
    Finder day(String day) =>
        find.descendant(of: sheet, matching: find.text(day));
    expect(endDate, findsNothing);
    await tester.tap(find.byKey(const ValueKey('create-multi-day')));
    await pumpFeatureUi(tester);
    expect(find.text('Wed 2 Dec'), findsOneWidget);

    // Tuesday 7:30 PM to 10 PM: it can end on Wednesday or Thursday.
    await tester.tap(endDate);
    await pumpFeatureUi(tester);
    for (final off in ['1', '4']) {
      await tester.tap(day(off));
    }
    await pumpFeatureUi(tester);
    expect(find.text('Use Wed 2 Dec'), findsOneWidget);
    await tester.tap(day('3'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Use Thu 3 Dec'));
    await pumpFeatureUi(tester);
    expect(sheet, findsNothing);
    expect(find.text('Thu 3 Dec'), findsOneWidget);
  });
}
