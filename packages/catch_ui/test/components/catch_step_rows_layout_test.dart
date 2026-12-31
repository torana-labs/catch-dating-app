import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

void main() {
  Widget section(int count, {String after = 'The next section'}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CatchSection(
        title: 'Guests',
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(height: 60, child: Text('Guest $i')),
        ],
      ),
      Text(after),
    ],
  );

  Widget page(Widget child, {bool scrolls = true}) => MaterialApp(
    theme: CatchTheme.light,
    home: CatchRoot(
      theme: CatchThemeMode.day,
      child: Material(
        child: scrolls
            ? SingleChildScrollView(child: child)
            : OverflowBox(maxHeight: double.infinity, child: child),
      ),
    ),
  );

  // The 600 px screen of these tests holds 13 rows of the shortest kind.
  testWidgets('a long list opens with one screen of rows, then keeps two more '
      'ready, down to its last row and what follows it', (tester) async {
    await tester.pumpWidget(page(section(600)));
    expect(find.text('Guest 0'), findsOneWidget);
    expect(find.textContaining('Guest '), findsNWidgets(13));

    await pumpUi(tester);
    expect(find.textContaining('Guest '), findsNWidgets(26));
    expect(
      tester.getBottomLeft(find.text('Guest 25')).dy,
      greaterThan(3 * 600),
    );

    await tester.scrollUntilVisible(
      find.text('Guest 599'),
      2500,
      maxScrolls: 200,
    );
    await tester.scrollUntilVisible(find.text('The next section'), 200);
    expect(find.textContaining('Guest '), findsNWidgets(600));
  });

  testWidgets('a list that fits the screen is built at once', (tester) async {
    await tester.pumpWidget(page(section(13)));
    expect(find.textContaining('Guest '), findsNWidgets(13));
    expect(find.text('The next section'), findsOneWidget);
  });

  testWidgets('a taller screen opens with more rows', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page(section(1500)));
    expect(find.textContaining('Guest '), findsNWidgets(25));
  });

  testWidgets('a list grows on a screen that reports no height', (
    tester,
  ) async {
    await tester.pumpWidget(
      page(MediaQuery(data: const MediaQueryData(), child: section(400))),
    );
    expect(find.textContaining('Guest '), findsNWidgets(8));
    await pumpUi(tester);
    expect(find.textContaining('Guest '), findsNWidgets(24));
    expect(
      tester.getBottomLeft(find.text('Guest 23')).dy,
      greaterThan(3 * 600),
    );
  });

  testWidgets('without a page that scrolls every row is built', (tester) async {
    await tester.pumpWidget(page(section(250), scrolls: false));
    expect(find.textContaining('Guest '), findsNWidgets(250));
  });

  testWidgets('a list that grows past the screen builds on from where it is', (
    tester,
  ) async {
    await tester.pumpWidget(page(section(10)));
    await tester.pumpWidget(page(section(400)));
    await tester.scrollUntilVisible(
      find.text('Guest 399'),
      2000,
      maxScrolls: 100,
    );
    expect(find.text('Guest 399'), findsOneWidget);
  });

  group('the room between cards', () {
    Widget cards(CatchSectionPlacement dividers, {int? columns}) => page(
      CatchSection(
        title: 'What matters most',
        dividers: dividers,
        columns: columns,
        children: [
          for (var i = 0; i < 4; i++)
            SizedBox(key: ValueKey('card-$i'), height: 60),
        ],
      ),
    );
    double gap(WidgetTester tester, int from) =>
        tester.getTopLeft(find.byKey(ValueKey('card-${from + 1}'))).dy -
        tester.getBottomLeft(find.byKey(ValueKey('card-$from'))).dy;

    testWidgets('spaced sets every card 12 px apart, with no lines', (
      tester,
    ) async {
      await tester.pumpWidget(cards(CatchSectionPlacement.spaced));
      expect([for (var i = 0; i < 3; i++) gap(tester, i)], [12, 12, 12]);
      expect(find.byType(CatchDivider), findsNothing);
    });

    testWidgets('none still adds no room', (tester) async {
      await tester.pumpWidget(cards(CatchSectionPlacement.none));
      expect([for (var i = 0; i < 3; i++) gap(tester, i)], [0, 0, 0]);
      expect(find.byType(CatchDivider), findsNothing);
    });

    testWidgets('spaced keeps its room in columns', (tester) async {
      await tester.pumpWidget(cards(CatchSectionPlacement.spaced, columns: 2));
      expect(gap(tester, 0), 12);
      expect(gap(tester, 2), 12);
    });

    testWidgets('a long spaced list keeps its room as it builds', (
      tester,
    ) async {
      await tester.pumpWidget(
        page(
          CatchSection(
            dividers: CatchSectionPlacement.spaced,
            children: [
              for (var i = 0; i < 400; i++)
                SizedBox(key: ValueKey('card-$i'), height: 60),
            ],
          ),
        ),
      );
      expect(gap(tester, 11), 12);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('card-150')),
        2000,
      );
      // The page's overscroll stretch springs back first.
      await pumpUi(tester);
      expect(gap(tester, 99), 12);
    });
  });

  testWidgets('a long table builds the same way', (tester) async {
    await tester.pumpWidget(
      page(
        CatchTable(
          columns: const [CatchTableColumn(label: 'Household')],
          children: [
            for (var i = 0; i < 700; i++)
              SizedBox(height: 60, child: Text('Guest $i')),
          ],
        ),
      ),
    );
    expect(find.textContaining('Guest '), findsNWidgets(13));
    await tester.scrollUntilVisible(
      find.text('Guest 699'),
      2500,
      maxScrolls: 100,
    );
    expect(find.text('Guest 699'), findsOneWidget);
  });
}
