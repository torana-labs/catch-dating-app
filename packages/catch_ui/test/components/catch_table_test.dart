import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: SizedBox(width: 600, child: child)),
);

const _columns = [
  CatchTableColumn(label: 'Item', flex: 5),
  CatchTableColumn(
    label: 'Guests',
    flex: 3,
    variant: CatchTableColumnVariant.number,
  ),
];

void main() {
  testWidgets(
    'renders sentence-case headers and lays rows out against columns',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const CatchTable(
            columns: _columns,
            children: [
              CatchTableRow.cells(
                cells: [
                  CatchTableCell.text('Venue deposit'),
                  CatchTableCell.number(6),
                ],
              ),
            ],
          ),
        ),
      );
      expect(find.text('Item'), findsOneWidget);
      expect(find.text('Guests'), findsOneWidget);
      final itemCell = tester.getRect(find.text('Venue deposit'));
      final ownerCell = tester.getRect(find.text('6'));
      expect(itemCell.left, lessThan(ownerCell.left));
      // Figures stand at the right edge of the row.
      final table = tester.getRect(find.byType(CatchTable));
      expect(table.right - ownerCell.right, lessThan(48));
    },
  );

  testWidgets('the scope publishes columns to descendants', (tester) async {
    late List<CatchTableColumn> seen;
    await tester.pumpWidget(
      _host(
        CatchTableScope(
          columns: _columns,
          child: Builder(
            builder: (context) {
              seen = CatchTableScope.columnsOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(seen, same(_columns));
  });
}
