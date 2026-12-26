import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

void main() {
  Future<void> pumpMenu(
    WidgetTester tester, {
    required List<CatchMenuItem<String>> items,
    void Function(BuildContext context, String value)? onSelected,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => CatchMenu<String>.anchored(
            items: items,
            onSelected: onSelected == null
                ? null
                : (value, _) => onSelected(context, value),
            builder: (context, controller, _) => TextButton(
              onPressed: controller.open,
              child: const Text('More'),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> pick(WidgetTester tester, String label) async {
    await tester.tap(find.text('More'));
    await pumpUi(tester);
    await tester.tap(find.text(label));
    await pumpUi(tester);
  }

  testWidgets('a pick closes the menu under what it opens', (tester) async {
    final picked = <String>[];
    await pumpMenu(
      tester,
      items: const [
        CatchMenuItem(value: 'edit', label: 'Edit'),
        CatchMenuItem(value: 'delete', label: 'Delete'),
      ],
      onSelected: (context, value) {
        picked.add(value);
        showDialog<void>(
          context: context,
          builder: (_) => const Text('What opens next'),
        );
      },
    );
    await pick(tester, 'Edit');

    expect(picked, ['edit']);
    expect(find.text('What opens next'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('an item with its own action closes the menu too', (
    tester,
  ) async {
    final picked = <String>[];
    await pumpMenu(
      tester,
      items: [
        CatchMenuItem(value: 'edit', label: 'Edit', onSelected: picked.add),
        const CatchMenuItem(value: 'delete', label: 'Delete'),
      ],
    );
    await pick(tester, 'Edit');

    expect(picked, ['edit']);
    expect(find.text('Delete'), findsNothing);
  });
}
