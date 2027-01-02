import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget row) => tester.pumpWidget(
  MaterialApp(
    home: CatchRoot(
      child: CatchScreen(body: CatchPageBody(child: row)),
    ),
  ),
);

const _dot = ValueKey<String>('catch-index-row-unread-dot');

void main() {
  testWidgets(
    'an unread row puts a dot under its time, beside the line there',
    (tester) async {
      await _pump(
        tester,
        CatchIndexRow(
          title: 'Asha',
          subtitle: 'See you at seven',
          emphasis: CatchIndexRowEmphasis.unread,
          onTap: () {},
          end: const CatchRowEnd.value('2m'),
        ),
      );
      expect(find.byKey(_dot), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(_dot)).dy,
        greaterThan(tester.getBottomLeft(find.text('2m')).dy),
      );
      expect(
        tester.getRect(find.byKey(_dot)).top,
        lessThan(tester.getRect(find.text('See you at seven')).bottom),
      );
    },
    variant: TargetPlatformVariant.mobile(),
  );

  testWidgets('a read row has no dot', (tester) async {
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Asha',
        onTap: () {},
        end: const CatchRowEnd.value('2m'),
      ),
    );
    expect(find.byKey(_dot), findsNothing);
  });
}
