import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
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
  testWidgets('a date reads as people say it and opens the phone\'s picker', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 812));
    final picked = <DateTime?>[];
    await tester.pumpWidget(
      _app(
        CatchDateField(
          label: 'Date',
          value: DateTime(2027, 1, 2),
          first: DateTime(2027),
          last: DateTime(2027, 12, 31),
          onChanged: picked.add,
        ),
      ),
    );
    expect(find.text('Sat 2 Jan 2027'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    await tester.tap(find.byType(CatchDateField));
    await pumpUi(tester);
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CatchWheelPickerSheet),
        matching: find.text('Date'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Done'));
    await pumpUi(tester);
    expect(picked, [DateTime(2027, 1, 2)]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a date out of range opens on the nearest day, not an error', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 812));
    await tester.pumpWidget(
      _app(
        CatchDateField(
          label: 'Date',
          value: DateTime(2026, 5),
          first: DateTime(2027, 3, 4),
          last: DateTime(2027, 12, 31),
          onChanged: (_) {},
        ),
      ),
    );
    await tester.tap(find.byType(CatchDateField));
    await pumpUi(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('an empty time asks for one, and a cancelled one stays empty', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 812));
    final picked = <TimeOfDay?>[];
    await tester.pumpWidget(
      _app(CatchTimeField(label: 'Starts', value: null, onChanged: picked.add)),
    );
    expect(find.text('Choose a time'), findsOneWidget);
    await tester.tap(find.byType(CatchTimeField));
    await pumpUi(tester);
    await tester.tap(find.text('Cancel'));
    await pumpUi(tester);
    expect(picked, isEmpty);
    await tester.tap(find.byType(CatchTimeField));
    await pumpUi(tester);
    await tester.tap(find.text('Done'));
    await pumpUi(tester);
    expect(picked, [const TimeOfDay(hour: 19, minute: 0)]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('only an optional value can be taken out', (tester) async {
    final heard = <TimeOfDay?>[];
    CatchTimeField field({required bool optional, bool locked = false}) =>
        CatchTimeField(
          label: 'Ends',
          value: const TimeOfDay(hour: 21, minute: 30),
          optional: optional,
          onChanged: locked ? null : heard.add,
        );
    await tester.pumpWidget(_app(field(optional: false)));
    expect(findByTooltip('Clear Ends'), findsNothing);
    await tester.pumpWidget(_app(field(optional: true, locked: true)));
    expect(findByTooltip('Clear Ends'), findsNothing);
    await tester.pumpWidget(_app(field(optional: true)));
    await tester.tap(findByTooltip('Clear Ends'));
    await pumpUi(tester);
    expect(heard, [null]);
    expect(find.byType(CatchWheelPickerSheet), findsNothing);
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

  testWidgets('many lengths scroll, open at the chosen one, without a search', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 500));
    await tester.pumpWidget(
      _app(
        CatchDurationField(
          label: 'How long',
          minutes: 720,
          steps: [for (var hours = 1; hours <= 20; hours++) hours * 60],
          onChanged: (_) {},
        ),
      ),
    );
    await tester.tap(find.byType(CatchDurationField));
    await pumpUi(tester);
    expect(find.byType(CatchSearchField), findsNothing);
    expect(
      find.descendant(
        of: find.byType(CatchSelectionSheet<int?>),
        matching: find.text('12 hours').hitTestable(),
      ),
      findsOneWidget,
    );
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

  testWidgets('several of a few are chips in view, and the last one stays', (
    tester,
  ) async {
    var values = {60, 120};
    Future<void> show({bool optional = false}) => tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CatchMultiChoiceField<int>(
            label: 'Lengths',
            values: values,
            options: _lengths,
            optional: optional,
            onChanged: (next) => setState(() => values = next),
          ),
        ),
      ),
    );
    await show();
    await tester.tap(find.text('1 hour'));
    await pumpUi(tester);
    expect(values, {120});
    await tester.tap(find.text('2 hours'));
    await pumpUi(tester);
    expect(values, {120}, reason: 'a field that needs an answer keeps one');
    expect(find.text('Keep at least one.'), findsOneWidget);
    await tester.tap(find.text('1 hour'));
    await pumpUi(tester);
    expect(find.text('Keep at least one.'), findsNothing);
    await tester.tap(find.text('1 hour'));
    await pumpUi(tester);
    await show(optional: true);
    await tester.tap(find.text('2 hours'));
    await pumpUi(tester);
    expect(values, isEmpty);
  });

  testWidgets('several of a long list are ticked in a sheet with a search', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 812));
    var values = {3};
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CatchMultiChoiceField<int>(
            label: 'Rooms',
            values: values,
            options: [
              for (var room = 1; room <= 40; room++)
                CatchSelectionMenuItem(value: room, label: 'Room $room'),
            ],
            onChanged: (next) => setState(() => values = next),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Room 3'));
    await pumpUi(tester);
    await tester.enterText(find.byType(TextField), '27');
    await pumpUi(tester);
    await tester.tap(find.text('Room 27'));
    await pumpUi(tester);
    expect(values, {3, 27});
    await tester.tap(find.text('Done'));
    await pumpUi(tester);
    expect(find.byType(CatchMultiChoiceSheet<int>), findsNothing);
    expect(find.text('Room 3, Room 27'), findsOneWidget);
  });

  for (final count in [5, 40]) {
    testWidgets('no more than the most are taken of $count', (tester) async {
      _useWindow(tester, const Size(390, 812));
      var values = {1, 2, 3};
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CatchMultiChoiceField<int>(
              label: 'Rooms',
              values: values,
              max: 2,
              options: [
                for (var room = 1; room <= count; room++)
                  CatchSelectionMenuItem(value: room, label: 'Room $room'),
              ],
              onChanged: (next) => setState(() => values = next),
            ),
          ),
        ),
      );
      if (count == 40) {
        await tester.tap(find.text('Room 1, Room 2, Room 3'));
        await pumpUi(tester);
      }
      // One more than the most, from an older answer, can still come out.
      await tester.tap(find.text('Room 3'));
      await pumpUi(tester);
      expect(values, {1, 2});
      await tester.tap(find.text('Room 4'));
      await pumpUi(tester);
      expect(values, {1, 2});
      expect(find.text('Pick up to 2.'), findsOneWidget);
      await tester.tap(find.text('Room 1'));
      await pumpUi(tester);
      expect(values, {2});
      expect(find.text('Pick up to 2.'), findsNothing);
    });
  }

  testWidgets('each of several choices shows the color of its format', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchMultiChoiceField<CatchFormat>(
            label: 'What you run',
            values: const {CatchFormat.run},
            options: const [
              CatchSelectionMenuItem(
                value: CatchFormat.games,
                label: 'Quizzes',
                format: CatchFormat.games,
              ),
              CatchSelectionMenuItem(
                value: CatchFormat.run,
                label: 'Social runs',
                format: CatchFormat.run,
              ),
            ],
            onChanged: (_) {},
          ),
        ),
      ),
    );

    // The picked chip fills with its color, and a check takes the dot's place.
    final dot = find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
          (widget.decoration as BoxDecoration).color ==
              CatchFormat.games.accent,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(CatchChip, 'Quizzes'),
        matching: dot,
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(CatchChip, 'Social runs'),
        matching: find.byIcon(CatchIcons.check),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a format puts its dot before the label, open and closed', (
    tester,
  ) async {
    _useWindow(tester, const Size(390, 812));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: _app(
          CatchChoiceField<String>(
            label: 'Color',
            value: 'rose',
            options: const [
              CatchSelectionMenuItem(
                value: 'rose',
                label: 'Rose',
                format: CatchFormat.games,
              ),
              CatchSelectionMenuItem(
                value: 'gold',
                label: 'Gold',
                format: CatchFormat.run,
              ),
              CatchSelectionMenuItem(value: 'ink', label: 'Ink'),
            ],
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final dot = find.byType(CatchMarker);
    expect(tester.getSize(dot), const Size.square(12));
    expect(
      tester.getCenter(dot).dy,
      closeTo(tester.getCenter(find.text('Rose')).dy, 1),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Color')),
      isSemantics(label: 'Color', value: 'Rose', isButton: true),
    );
    await tester.tap(find.text('Rose'));
    await pumpUi(tester);
    final list = find.byType(CatchSelectionSheet<String?>);
    expect(find.descendant(of: list, matching: dot), findsNWidgets(2));
    // One without a dot starts where the others do.
    expect(
      tester.getTopLeft(find.text('Ink')).dx,
      tester.getTopLeft(find.text('Gold')).dx,
    );
    semantics.dispose();
  });

  testWidgets('locked, it opens nothing', (tester) async {
    await tester.pumpWidget(
      _app(
        const CatchTimeField(
          label: 'Starts',
          value: TimeOfDay(hour: 19, minute: 30),
          onChanged: null,
        ),
      ),
    );
    await tester.tap(find.byType(CatchTimeField));
    await pumpUi(tester);
    expect(find.text('7:30 PM'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });
}
