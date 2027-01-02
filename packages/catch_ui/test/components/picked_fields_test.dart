import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';
import '../support/tooltip_finder.dart';

const _lengths = [
  CatchSelectionMenuItem(value: 60, label: '1 hour'),
  CatchSelectionMenuItem(
    value: 90,
    label:
        'An hour and a half, which leaves room for the slowest group to finish '
        'its last question',
  ),
  CatchSelectionMenuItem(value: 120, label: '2 hours'),
];

Widget _app(Widget child, {double width = 390}) => MaterialApp(
  theme: CatchTheme.light,
  home: CatchRoot(
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

void _useWindow(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('only an optional value can be taken out', (tester) async {
    final heard = <int?>[];
    CatchChoiceField<int> field({
      required bool optional,
      bool locked = false,
    }) => CatchChoiceField(
      label: 'Length',
      value: 60,
      options: _lengths,
      optional: optional,
      onChanged: locked ? null : heard.add,
    );
    await tester.pumpWidget(_app(field(optional: false)));
    expect(findByTooltip('Clear Length'), findsNothing);
    await tester.pumpWidget(_app(field(optional: true, locked: true)));
    expect(findByTooltip('Clear Length'), findsNothing);
    await tester.pumpWidget(_app(field(optional: true)));
    await tester.tap(findByTooltip('Clear Length'));
    await pumpUi(tester);
    expect(heard, [null]);
    expect(find.byType(CatchSelectionSheet<int?>), findsNothing);
  });

  testWidgets('a choice opens a sheet on a phone, whole words and all', (
    tester,
  ) async {
    _useWindow(tester, const Size(320, 700));
    final picked = <int?>[];
    await tester.pumpWidget(
      _app(
        CatchChoiceField<int>(
          label: 'Length',
          value: 90,
          options: _lengths,
          onChanged: picked.add,
        ),
        width: 320,
      ),
    );
    final value = tester.renderObject<RenderBox>(find.text(_lengths[1].label));
    expect(value.size.height, greaterThan(40));
    await tester.tap(find.byType(CatchChoiceField<int>));
    await pumpUi(tester);
    expect(find.byType(CatchSelectionSheet<int?>), findsOneWidget);
    await tester.tap(find.text('2 hours'));
    await pumpUi(tester);
    expect(picked, [120]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a wide window it opens a menu under the box', (tester) async {
    _useWindow(tester, const Size(1200, 800));
    final picked = <int?>[];
    await tester.pumpWidget(
      _app(
        CatchChoiceField<int>(
          label: 'Length',
          value: 60,
          options: _lengths,
          onChanged: picked.add,
        ),
      ),
    );
    await tester.tap(find.byType(CatchChoiceField<int>));
    await pumpUi(tester);
    expect(find.byType(CatchSelectionSheet<int?>), findsNothing);
    await tester.tap(find.text('2 hours'));
    await pumpUi(tester);
    expect(picked, [120]);
  });

  testWidgets('a list taller than the screen opens at the chosen one', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 500));
    await tester.pumpWidget(
      _app(
        CatchChoiceField<int>(
          label: 'Room',
          value: 14,
          options: [
            for (var i = 1; i <= 15; i++)
              CatchSelectionMenuItem(value: i, label: 'Room $i'),
          ],
          onChanged: (_) {},
        ),
      ),
    );
    await tester.tap(find.byType(CatchChoiceField<int>));
    await pumpUi(tester);
    final row = find.descendant(
      of: find.byType(CatchSelectionSheet<int?>),
      matching: find.text('Room 14'),
    );
    expect(tester.getRect(row).bottom, lessThanOrEqualTo(500));
    expect(row.hitTestable(), findsOneWidget);
  });

  testWidgets('a long list opens with a search', (tester) async {
    _useWindow(tester, const Size(390, 812));
    final picked = <int?>[];
    await tester.pumpWidget(
      _app(
        CatchChoiceField<int>(
          label: 'Room',
          value: null,
          options: [
            for (var i = 1; i <= 40; i++)
              CatchSelectionMenuItem(value: i, label: 'Room $i'),
          ],
          onChanged: picked.add,
        ),
      ),
    );
    await tester.tap(find.byType(CatchChoiceField<int>));
    await pumpUi(tester);
    await tester.enterText(find.byType(TextField), '37');
    await pumpUi(tester);
    await tester.tap(find.text('Room 37'));
    await pumpUi(tester);
    expect(picked, [37]);
  });

  testWidgets('a length reads in its largest whole unit, an old one included', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 812));
    final picked = <int?>[];
    await tester.pumpWidget(
      _app(
        CatchDurationField(
          label: 'How long',
          minutes: 75,
          steps: const [45, 120, 1440],
          onChanged: picked.add,
        ),
      ),
    );
    expect(find.text('75 min'), findsOneWidget);
    await tester.tap(find.byType(CatchDurationField));
    await pumpUi(tester);
    expect(
      [
        for (final row in tester.widgetList<CatchMenuRow<int?>>(
          find.byType(CatchMenuRow<int?>),
        ))
          row.item.label,
      ],
      ['45 min', '75 min', '2 hours', '1 day'],
    );
    await tester.tap(find.text('1 day'));
    await pumpUi(tester);
    expect(picked, [1440]);
  });

  testWidgets('it takes the room a text field does, so a list stays even', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            CatchTextField(label: 'Name', value: 'Quiz', onChanged: (_) {}),
            const CatchPickerField(
              label: 'Place',
              text: 'Lantern Lane',
              onOpen: null,
            ),
          ],
        ),
      ),
    );
    final name = tester.getRect(find.byType(CatchTextField));
    final place = tester.getRect(find.byType(CatchPickerField));
    expect(place.height, name.height);
    expect(
      tester.getTopLeft(find.text('Place')).dy - place.top,
      tester.getTopLeft(find.text('Name')).dy - name.top,
    );
  });

  testWidgets('a screen reader hears one button with its value, and the '
      'keyboard opens it', (tester) async {
    final semantics = tester.ensureSemantics();
    var opened = 0;
    await tester.pumpWidget(
      _app(
        CatchPickerField(
          label: 'Place',
          text: 'Lantern Lane',
          optional: true,
          onOpen: () => opened++,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Place, optional')),
      isSemantics(
        label: 'Place, optional',
        value: 'Lantern Lane',
        isButton: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    Focus.of(tester.element(find.text('Lantern Lane'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, 1);
  });

  testWidgets('locked, it opens nothing', (tester) async {
    await tester.pumpWidget(
      _app(
        const CatchChoiceField<int>(
          label: 'Length',
          value: 60,
          options: _lengths,
          onChanged: null,
        ),
      ),
    );
    await tester.tap(find.byType(CatchChoiceField<int>));
    await pumpUi(tester);
    expect(find.text('1 hour'), findsOneWidget);
    expect(find.text('2 hours'), findsNothing);
  });
}
