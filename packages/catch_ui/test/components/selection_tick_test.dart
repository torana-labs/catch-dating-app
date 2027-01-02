import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a control that holds its own value, and lists each tick the phone
/// was asked for.
Future<List<Object?>> _pump<T>(
  WidgetTester tester,
  T start,
  Widget Function(T value, ValueChanged<T> onChanged) control,
) async {
  final ticks = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  var value = start;
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) =>
              control(value, (next) => setState(() => value = next)),
        ),
      ),
    ),
  );
  return ticks;
}

const _tick = 'HapticFeedbackType.selectionClick';

typedef _Choice = Widget Function(String value, ValueChanged<String> onChanged);

void main() {
  testWidgets('a checkbox ticks each way', (tester) async {
    final ticks = await _pump(
      tester,
      false,
      (value, onChanged) => CatchCheckboxInput(
        value: value,
        label: 'Bring a friend',
        onChanged: onChanged,
      ),
    );
    await tester.tap(find.text('Bring a friend'));
    await tester.pump();
    expect(ticks, [_tick]);
    await tester.tap(find.text('Bring a friend'));
    await tester.pump();
    expect(ticks, [_tick, _tick]);
  });

  testWidgets('a checkbox that is not allowed to change is silent', (
    tester,
  ) async {
    final ticks = await _pump(
      tester,
      true,
      (value, onChanged) => CatchCheckboxInput(
        value: value,
        label: 'The last one',
        onChanged: (_) {},
      ),
    );
    await tester.tap(find.text('The last one'));
    await tester.pump();
    expect(ticks, isEmpty);
  });

  testWidgets('picking a person ticks once, wherever the row is tapped', (
    tester,
  ) async {
    final ticks = await _pump(
      tester,
      false,
      (value, onChanged) => CatchPersonRow.pick(
        name: 'Asha Rao',
        selected: value,
        onChanged: onChanged,
      ),
    );
    await tester.tap(find.text('Asha Rao'));
    await tester.pump();
    expect(ticks, [_tick]);
    await tester.tapAt(tester.getCenter(find.byType(Checkbox)));
    await tester.pump();
    expect(ticks, [_tick, _tick]);
  });

  for (final (name, control) in <(String, _Choice)>[
    (
      'a tile',
      (value, onChanged) => Column(
        children: [
          for (final title in ['Quiz', 'Run'])
            CatchChoiceTile(
              title: title,
              variant: CatchChoiceTileVariant.tile,
              contractExemption: 'A test.',
              selected: value == title,
              onTap: () => onChanged(title),
            ),
        ],
      ),
    ),
    (
      'a number over a list',
      (value, onChanged) => CatchMetricPicker<String>(
        label: 'Kinds of event',
        options: const [
          CatchOption(value: 'Quiz', label: 'Quiz', count: 3),
          CatchOption(value: 'Run', label: 'Run', count: 5),
        ],
        selected: value,
        onChanged: onChanged,
      ),
    ),
    (
      'a page of the screen',
      (value, onChanged) => CatchPageTabBar<String>.pages(
        options: const [
          CatchOption(value: 'Quiz', label: 'Quiz'),
          CatchOption(value: 'Run', label: 'Run'),
        ],
        selected: value,
        onChanged: onChanged,
      ),
    ),
    (
      'a value of a setting',
      (value, onChanged) => CatchPageTabBar<String>.segmented(
        options: const [
          CatchOption(value: 'Quiz', label: 'Quiz'),
          CatchOption(value: 'Run', label: 'Run'),
        ],
        selected: value,
        onChanged: onChanged,
      ),
    ),
    (
      'an answer chip',
      (value, onChanged) => Column(
        children: [
          for (final title in ['Quiz', 'Run'])
            CatchChip.choice(
              label: title,
              selected: value == title,
              mode: CatchChipMode.single,
              onPressed: () => onChanged(title),
            ),
        ],
      ),
    ),
    (
      'an answer button',
      (value, onChanged) => CatchAnswerInput<String>(
        options: const [
          CatchOption(value: 'Quiz', label: 'Quiz'),
          CatchOption(value: 'Run', label: 'Run'),
        ],
        value: value,
        onChanged: onChanged,
      ),
    ),
    (
      'a row of a menu',
      (value, onChanged) => Column(
        children: [
          for (final title in ['Quiz', 'Run'])
            CatchMenuRow<String>(
              item: CatchMenuItem(
                value: title,
                label: title,
                selected: value == title,
                variant: CatchMenuItemVariant.choice,
              ),
              onSelected: (picked, _) => onChanged(picked),
            ),
        ],
      ),
    ),
  ]) {
    testWidgets('$name ticks when it is picked, not when it already is', (
      tester,
    ) async {
      final ticks = await _pump(tester, 'Quiz', control);
      await tester.tap(find.text('Quiz'));
      await tester.pump();
      expect(ticks, isEmpty);
      await tester.tap(find.text('Run'));
      await tester.pump();
      expect(ticks, [_tick]);
    });
  }

  testWidgets('a chip that keeps its choice when tapped again is silent', (
    tester,
  ) async {
    final ticks = await _pump(
      tester,
      'Quiz',
      (value, onChanged) => Column(
        children: [
          for (final title in ['Quiz', 'Run'])
            CatchChip.selectable(
              label: title,
              selected: value == title,
              contractExemption: 'A test.',
              onChanged: (_) => onChanged(title),
            ),
        ],
      ),
    );
    await tester.tap(find.text('Quiz'));
    await tester.pump();
    expect(ticks, isEmpty);
    await tester.tap(find.text('Run'));
    await tester.pump();
    expect(ticks, [_tick]);
  });

  testWidgets('an answer taken back ticks, one that stands does not', (
    tester,
  ) async {
    for (final clears in [true, false]) {
      final ticks = await _pump<String?>(
        tester,
        'Yes',
        (value, onChanged) => CatchAnswerInput<String>(
          key: ValueKey(clears),
          options: const [
            CatchOption(value: 'Yes', label: 'Yes'),
            CatchOption(value: 'No', label: 'No'),
          ],
          value: value,
          onChanged: onChanged,
          onGivenPressed: clears ? () => onChanged(null) : () {},
        ),
      );
      await tester.tap(find.text('Yes'));
      await tester.pump();
      expect(ticks, clears ? [_tick] : isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('a filter chip ticks on and off, a command does not', (
    tester,
  ) async {
    final ticks = await _pump(
      tester,
      false,
      (value, onChanged) => Column(
        children: [
          CatchChip.selectable(
            label: 'Tonight',
            selected: value,
            contractExemption: 'A test.',
            onChanged: onChanged,
          ),
          CatchChip.filter(label: 'Add a tag', onPressed: () {}),
        ],
      ),
    );
    await tester.tap(find.text('Add a tag'));
    await tester.pump();
    expect(ticks, isEmpty);
    await tester.tap(find.text('Tonight'));
    await tester.pump();
    await tester.tap(find.text('Tonight'));
    await tester.pump();
    expect(ticks, [_tick, _tick]);
  });

  testWidgets('a choice that changes by itself is silent', (tester) async {
    final ticks = await _pump(
      tester,
      false,
      (value, onChanged) => Column(
        children: [
          CatchChoiceTile(
            title: 'Quiz',
            variant: CatchChoiceTileVariant.tile,
            contractExemption: 'A test.',
            selected: value,
            onTap: () {},
          ),
          TextButton(onPressed: () => onChanged(true), child: const Text('Go')),
        ],
      ),
    );
    await tester.tap(find.text('Quiz'));
    await tester.pump();
    await tester.tap(find.text('Go'));
    await tester.pump();
    expect(ticks, isEmpty);
  });

  testWidgets('a stepper ticks each step and stops at its end', (tester) async {
    final ticks = await _pump<num>(
      tester,
      1,
      (value, onChanged) => CatchStepper(
        value: value,
        min: 0,
        max: 2,
        decreaseSemanticLabel: 'Fewer',
        increaseSemanticLabel: 'More',
        onChanged: onChanged,
      ),
    );
    for (var press = 0; press < 3; press++) {
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump();
    }
    expect(ticks, [_tick]);
  });

  testWidgets('a stepper field ticks a step and not a typed number', (
    tester,
  ) async {
    final ticks = await _pump(
      tester,
      20,
      (value, onChanged) => CatchStepperField(
        copy: CatchCopy.english.field,
        title: 'Places',
        value: value,
        min: 1,
        max: 50,
        contractExemption: 'A test.',
        decreaseSemanticLabel: 'Fewer places',
        increaseSemanticLabel: 'More places',
        onChanged: onChanged,
      ),
    );
    await tester.enterText(find.byType(TextField), '30');
    await tester.pump();
    expect(ticks, isEmpty);
    await tester.tap(find.bySemanticsLabel('More places'));
    await tester.pump();
    expect(ticks, [_tick]);
  });

  testWidgets('a slider ticks once per step it crosses', (tester) async {
    final reported = <double>[];
    final ticks = await _pump(
      tester,
      0.0,
      (value, onChanged) => CatchSliderInput(
        value: value,
        min: 0,
        max: 4,
        divisions: 4,
        onChanged: (next) {
          reported.add(next);
          onChanged(next);
        },
      ),
    );
    final box = tester.getRect(find.byType(Slider));
    final drag = await tester.startGesture(
      box.centerLeft + const Offset(24, 0),
    );
    for (var moved = 0.0; moved < box.width - 48; moved += 20) {
      await drag.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    await drag.up();
    await tester.pump();
    expect(reported, [1, 2, 3, 4]);
    expect(ticks, hasLength(4));
  });

  testWidgets('a range with steps ticks and a smooth one does not', (
    tester,
  ) async {
    for (final divisions in [null, 10]) {
      final ticks = await _pump(
        tester,
        const RangeValues(2, 8),
        (value, onChanged) => CatchRangeInput(
          key: ValueKey(divisions),
          values: value,
          min: 0,
          max: 10,
          divisions: divisions,
          onChanged: onChanged,
        ),
      );
      final box = tester.getRect(find.byType(RangeSlider));
      await tester.tapAt(box.centerRight - const Offset(30, 0));
      await tester.pump();
      expect(ticks, divisions == null ? isEmpty : [_tick]);
    }
  });

  testWidgets('a calendar ticks on another day', (tester) async {
    final ticks = await _pump(
      tester,
      DateTime(2027, 1, 12),
      (value, onChanged) => CatchCalendar(
        month: DateTime(2027),
        label: 'Date',
        value: value,
        onChanged: onChanged,
      ),
    );
    await tester.tap(find.text('12'));
    await tester.pump();
    expect(ticks, isEmpty);
    await tester.tap(find.text('13'));
    await tester.pump();
    expect(ticks, [_tick]);
  });
}
