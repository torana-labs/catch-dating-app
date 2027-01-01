import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('avatar row preserves empty, count-only and bounded collections', (
    tester,
  ) async {
    String countLabel(int count) => '+$count';
    List<CatchPersonAvatarItem> people(int count) => [
      for (final name in const [
        'Asha Shah',
        'Riya Shah',
        'Maya Patel',
        'Dev Rao',
        'Ira Sen',
        'Kabir Jain',
        'Nila Bose',
        'Omar Khan',
      ].take(count))
        CatchPersonAvatarItem(name: name),
    ];
    for (final sample in [
      (people(0), 4, true, 0, 0.0, null),
      (people(8), 0, true, 1, 32.0, '+8'),
      (people(8), 0, false, 0, 0.0, null),
      (people(8), 2, true, 3, 78.0, '+6'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: CatchAvatarRow(
                items: sample.$1,
                limit: sample.$2,
                showOverflowCount: sample.$3,
                countLabelBuilder: countLabel,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(CatchAvatar), findsNWidgets(sample.$4));
      expect(
        tester.getSize(find.byType(CatchAvatarRow)),
        Size(sample.$5, sample.$4 == 0 ? 0 : 32),
      );
      if (sample.$6 case final label?) {
        expect(find.text(label), findsOneWidget);
      }
      // The limit controls visible identities; the overflow is a separate slot.
      expect(find.text('MP'), findsNothing);
      final avatars = find.byType(CatchAvatar).evaluate().toList();
      if (avatars.length > 1) {
        expect(
          tester.getTopLeft(find.widgetWithText(CatchAvatar, 'RS')).dx -
              tester.getTopLeft(find.widgetWithText(CatchAvatar, 'AS')).dx,
          23,
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('shared avatar stack uses translated overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchAvatarRow(
            items: [
              for (var index = 0; index < 5; index++)
                const CatchPersonAvatarItem(name: 'Asha Shah'),
            ],
            size: 96,
            limit: 1,
            countLabelBuilder: (count) => '$count invités',
          ),
        ),
      ),
    );
    expect(find.text('AS'), findsOneWidget);
    expect(find.text('4 invités'), findsOneWidget);
    expect(find.text('+4'), findsNothing);
    expect(find.byType(CatchAvatar), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
