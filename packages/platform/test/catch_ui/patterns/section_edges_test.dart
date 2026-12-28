import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/section_edges.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _side = EdgeInsets.symmetric(horizontal: CatchSpacing.screenPx);
const _section = CatchSection(
  title: 'Month by month',
  children: [CatchText('December')],
);

void main() {
  Future<List<String>> judge(WidgetTester tester, Widget body) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: ListView(children: [body])),
      ),
    );
    return sectionsOffTheirEdge(tester);
  }

  testWidgets('a section on the page margin passes', (tester) async {
    expect(
      await judge(tester, const Padding(padding: _side, child: _section)),
      isEmpty,
    );
  });

  testWidgets('a second margin around a section is caught', (tester) async {
    final found = await judge(
      tester,
      const Padding(
        padding: _side,
        child: Padding(padding: _side, child: _section),
      ),
    );
    expect(found.single, contains('"Month by month" starts 40 px'));
  });

  testWidgets('a section with no margin at all is caught', (tester) async {
    expect(await judge(tester, _section), hasLength(1));
  });

  testWidgets('a section in a card is measured from the card', (tester) async {
    expect(
      await judge(
        tester,
        const Padding(
          padding: _side,
          child: CatchSurface(child: _section),
        ),
      ),
      isEmpty,
    );
  });
}
