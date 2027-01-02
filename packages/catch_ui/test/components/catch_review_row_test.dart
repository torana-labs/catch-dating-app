import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget row) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: SingleChildScrollView(child: CatchSection(children: [row])),
  ),
);

void main() {
  testWidgets('the words come before the date, and the reply last', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const CatchReviewRow(
          title: 'Neha',
          stars: '5 stars',
          body: 'Clear routes.',
          date: 'May 2026',
          reply: 'Mira replied: See you Sunday.',
          onTap: null,
        ),
      ),
    );
    final tops = [
      for (final text in [
        'Neha',
        'Clear routes.',
        'May 2026',
        'Mira replied: See you Sunday.',
      ])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('5 stars'), findsOneWidget);
  });

  testWidgets('a long review is never cut, and a tap opens it', (tester) async {
    var opened = 0;
    final words = List.filled(60, 'A table that turned into a team.').join(' ');
    await tester.pumpWidget(
      _host(
        CatchReviewRow(
          title: 'Tuesday quiz',
          stars: '4 stars',
          body: words,
          onTap: () => opened += 1,
        ),
      ),
    );
    expect(tester.widget<Text>(find.text(words)).maxLines, isNull);
    await tester.tap(find.text('Tuesday quiz'));
    expect(opened, 1);
  });
}
