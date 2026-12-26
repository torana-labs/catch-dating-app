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

  testWidgets('a long list builds as the page scrolls, down to its last row '
      'and what follows it', (tester) async {
    await tester.pumpWidget(page(section(1500)));
    await pumpUi(tester);
    expect(find.text('Guest 0'), findsOneWidget);
    expect(find.text('Guest 1499'), findsNothing);
    expect(find.textContaining('Guest '), findsNWidgets(100));

    await tester.scrollUntilVisible(
      find.text('Guest 1499'),
      2500,
      maxScrolls: 200,
    );
    await tester.scrollUntilVisible(find.text('The next section'), 200);
    expect(find.textContaining('Guest '), findsNWidgets(1500));
  });

  testWidgets('an ordinary list is built whole', (tester) async {
    await tester.pumpWidget(page(section(100)));
    expect(find.textContaining('Guest '), findsNWidgets(100));
  });

  testWidgets('without a page that scrolls every row is built', (tester) async {
    await tester.pumpWidget(page(section(250), scrolls: false));
    expect(find.textContaining('Guest '), findsNWidgets(250));
  });

  testWidgets('a list that grows past a step builds on from where it is', (
    tester,
  ) async {
    await tester.pumpWidget(page(section(90)));
    await tester.pumpWidget(page(section(400)));
    await tester.scrollUntilVisible(find.text('Guest 399'), 2000);
    expect(find.text('Guest 399'), findsOneWidget);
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
    await pumpUi(tester);
    expect(find.textContaining('Guest '), findsNWidgets(100));
    await tester.scrollUntilVisible(find.text('Guest 699'), 2500);
    expect(find.text('Guest 699'), findsOneWidget);
  });
}
