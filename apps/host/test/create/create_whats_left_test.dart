import 'package:catch_host_app/create/create_screen.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/create/create_live_screen_support.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  final screen = find.byKey(const ValueKey<String>('create-whats-left'));
  Finder row(String step) => find.byKey(ValueKey<String>('create-left-$step'));
  Finder button(String label) => find.widgetWithText(CatchButton, label);

  /// Create opened from a page, so closing it can be seen.
  Future<CreateScreenHarness> open(
    WidgetTester tester, {
    bool onlyOnPhone = true,
    double width = 390,
    double textScale = 1,
  }) async {
    final harness = CreateScreenHarness();
    await harness.pump(
      tester,
      width: width,
      textScale: textScale,
      whatsLeft: true,
      draft: (draft) =>
          onlyOnPhone ? draft.copyWith(eventCreateReceiptEventId: null) : draft,
      frame: (page) => Builder(
        builder: (context) => Navigator(
          onGenerateInitialRoutes: (_, _) => [
            MaterialPageRoute<void>(builder: (_) => const Text('Events list')),
            MaterialPageRoute<void>(builder: (_) => page),
          ],
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    return harness;
  }

  testWidgets('a draft opened again lists what is left and what is done', (
    tester,
  ) async {
    await open(tester);
    expect(screen, findsOneWidget);
    expect(find.text('Event draft · Only on this device'), findsOneWidget);
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    // A place and a price.
    expect(find.text('2 things left'), findsOneWidget);
    expect(row('basics'), findsOneWidget);
    expect(row('when'), findsNothing);
    expect(row('plan'), findsOneWidget);

    await tester.tap(button('Carry on'));
    await pumpFeatureUi(tester);
    expect(
      find.byKey(const ValueKey<String>('create-step-when')),
      findsOneWidget,
    );
    await tester.tap(findByTooltip('Back'));
    await pumpFeatureUi(tester);
    expect(screen, findsOneWidget);
  });

  testWidgets('Finish later keeps the change and says where it is', (
    tester,
  ) async {
    final harness = await open(tester);
    await tester.tap(row('basics'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('create-name')),
        matching: find.byType(EditableText),
      ),
      'Wednesday Trivia Night',
    );
    await tester.tap(button('Finish later'));
    await pumpFeatureUi(tester);

    expect(find.byType(CreateScreen), findsNothing);
    expect(find.text('Events list'), findsOneWidget);
    expect(harness.kept.last.name, 'Wednesday Trivia Night');
    expect(find.text('Kept. Carry on from Drafts in Events.'), findsOneWidget);
  });

  testWidgets('leaving a draft that did not change asks and says nothing', (
    tester,
  ) async {
    final harness = await open(tester);
    await tester.tap(button('Finish later'));
    await pumpFeatureUi(tester);
    expect(find.text('Events list'), findsOneWidget);
    expect(harness.kept, isEmpty);
    expect(find.textContaining('Kept.'), findsNothing);
  });

  final deleteRow = find.byKey(const ValueKey<String>('create-delete-draft'));

  testWidgets('Delete draft asks first, then closes', (tester) async {
    await open(tester);
    await tester.tap(deleteRow);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Keep it'));
    await pumpFeatureUi(tester);
    expect(screen, findsOneWidget);

    await tester.tap(deleteRow);
    await pumpFeatureUi(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(CatchDialog<bool>),
        matching: find.text('Delete draft'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Events list'), findsOneWidget);
  });

  testWidgets('a draft the team has is not deleted from here', (tester) async {
    await open(tester, onlyOnPhone: false);
    expect(screen, findsOneWidget);
    expect(
      find.text('Event draft · Your team can open it too'),
      findsOneWidget,
    );
    expect(deleteRow, findsNothing);
  });

  testWidgets('it all fits at 320 with double text', (tester) async {
    await open(tester, width: 320, textScale: 2);
    expect(screen, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wide window opens the editor and Close closes it', (
    tester,
  ) async {
    await open(tester, width: 1280);
    expect(screen, findsNothing);
    expect(find.byKey(const ValueKey('create-editor')), findsOneWidget);
    await tester.tap(findByTooltip('Close'));
    await pumpFeatureUi(tester);
    expect(find.text('Events list'), findsOneWidget);
  });
}
