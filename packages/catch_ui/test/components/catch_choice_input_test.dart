import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: SizedBox(width: 320, child: child)),
);

void main() {
  for (final useCards in [false, true]) {
    for (final autoClose in [false, true]) {
      testWidgets(
        '${useCards ? 'cards' : 'chips'} commit before notifying, autoClose=$autoClose',
        (tester) async {
          final events = <String>[];
          await tester.pumpWidget(
            MaterialApp(
              theme: CatchTheme.light,
              home: Scaffold(
                body: NotificationListener<CatchFieldChoicePickedNotification>(
                  onNotification: (notification) {
                    events.add('close:${notification.autoClose}');
                    return true;
                  },
                  child: useCards
                      ? CatchChoiceInput<String>.described(
                          values: const ['Morning', 'Evening'],
                          selected: {'Morning'},
                          autoClose: autoClose,
                          onChanged: (selection) =>
                              events.add(selection.single),
                          itemLabelBuilder: (value) => value,
                          itemSubtitleBuilder: (value) => '$value details',
                        )
                      : CatchChoiceInput<String>(
                          values: const ['Morning', 'Evening'],
                          selected: const {'Morning'},
                          autoClose: autoClose,
                          mode: CatchChipMode.single,
                          itemLabelBuilder: (value) => value,
                          onChanged: (values) => events.add(values.single),
                        ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Evening'));
          expect(events, ['Evening', if (autoClose) 'close:true']);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('multi-choice commits without requesting disclosure close', (
    tester,
  ) async {
    var notifications = 0;
    Set<String>? selection;
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: NotificationListener<CatchFieldChoicePickedNotification>(
            onNotification: (_) {
              notifications++;
              return true;
            },
            child: CatchChoiceInput<String>(
              values: const ['Morning', 'Evening'],
              selected: const {'Morning'},
              autoClose: true,
              mode: CatchChipMode.multiple,
              itemLabelBuilder: (value) => value,
              onChanged: (values) => selection = values,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Evening'));
    expect(selection, {'Morning', 'Evening'});
    expect(notifications, 0);
  });

  testWidgets(
    'described input starts empty, filters values and commits before close',
    (tester) async {
      var selected = <int>{};
      final events = <String>[];
      await tester.pumpWidget(
        _app(
          NotificationListener<CatchFieldChoicePickedNotification>(
            onNotification: (notification) {
              events.add('close:${notification.autoClose}');
              return true;
            },
            child: StatefulBuilder(
              builder: (context, setState) => CatchChoiceInput<int>.described(
                values: const [1, 2, 3],
                selected: selected,
                itemLabelBuilder: (value) => 'Option $value',
                itemSubtitleBuilder: (value) => 'Explanation $value',
                itemKeyBuilder: (value) => ValueKey('option-$value'),
                contract: const CatchContractFieldConstraints(
                  path: 'test.choice',
                  valueTypes: ['string'],
                  enumValues: ['1', '2'],
                ),
                contractValueBuilder: (value) => '$value',
                autoClose: true,
                onChanged: (next) {
                  events.add('pick:${next.single}');
                  setState(() => selected = next);
                },
              ),
            ),
          ),
        ),
      );
      expect(find.byType(CatchChoiceRow), findsNWidgets(2));
      expect(find.text('Option 3'), findsNothing);
      expect(
        tester
            .widgetList<CatchChoiceRow>(find.byType(CatchChoiceRow))
            .every((tile) => !tile.selected),
        isTrue,
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('option-2'))).dy -
            tester.getBottomLeft(find.byKey(const ValueKey('option-1'))).dy,
        lessThan(CatchSpacing.s2),
        reason: 'One box of rows, not a card each',
      );
      await tester.tap(find.text('Explanation 2'));
      await tester.pump();
      expect(events, ['pick:2', 'close:true']);
      expect(selected, {2});
      events.clear();
      await tester.tap(find.byKey(const ValueKey('option-2')));
      await tester.pump();
      expect(selected, {2});
      expect(events, ['pick:2', 'close:true']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'same-label described choices keep their own answer through reordering',
    (tester) async {
      var values = [1, 2];
      var selected = <int>{1};
      late StateSetter rebuild;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return CatchChoiceInput<int>.described(
                values: values,
                selected: selected,
                itemLabelBuilder: (_) => 'Same title',
                itemSubtitleBuilder: (value) => 'Choice $value',
                onChanged: (next) => setState(() => selected = next),
              );
            },
          ),
        ),
      );
      Finder tile(int value) =>
          find.widgetWithText(CatchChoiceRow, 'Choice $value');
      await tester.tap(find.text('Choice 2'));
      await tester.pump();
      rebuild(() => values = [2, 1]);
      await tester.pump();
      expect(tester.widget<CatchChoiceRow>(tile(1)).selected, isFalse);
      expect(tester.widget<CatchChoiceRow>(tile(2)).selected, isTrue);
      expect(selected, {2});
      expect(tester.takeException(), isNull);
    },
  );
}
