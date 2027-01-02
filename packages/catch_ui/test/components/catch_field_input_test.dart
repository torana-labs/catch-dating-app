import 'dart:ui' show Tristate;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

/// What every typed field does, whatever it takes: its words for a screen
/// reader, its limits, its focus and how its save shows.
void main() {
  testWidgets('a form\'s limits stop the typing and say what is wrong', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    final changes = <String>[];
    await _pump(
      tester,
      CatchFormScope(
        limits: const {
          'code': CatchFieldLimits(
            required: true,
            minLength: 2,
            maxLength: 3,
            pattern: r'^[A-Z]+$',
          ),
        },
        child: Form(
          key: form,
          child: CatchTextField(
            label: 'Code',
            field: 'code',
            value: '',
            onChanged: changes.add,
          ),
        ),
      ),
    );
    for (final (typed, problem) in [
      ('', 'Code is required'),
      ('A', 'Code must be at least 2 characters'),
      ('ab', 'Enter a valid Code'),
      ('ABC', null),
    ]) {
      await tester.enterText(find.byType(TextField), typed);
      expect(form.currentState!.validate(), problem == null, reason: typed);
      await pumpUi(tester);
      if (problem != null) expect(find.text(problem), findsOneWidget);
    }
    await tester.enterText(find.byType(TextField), 'ABCD');
    expect(changes.last, 'ABC');
  });

  testWidgets(
    'a screen reader hears one text field, its label and "optional"',
    (tester) async {
      final semantics = tester.ensureSemantics();
      for (final (optional, label) in [
        (true, 'Job title, optional'),
        (false, 'Job title'),
      ]) {
        await _pump(
          tester,
          CatchTextField(
            label: 'Job title',
            value: '',
            optional: optional,
            onChanged: (_) {},
          ),
        );
        expect(find.bySemanticsLabel(label), findsOneWidget);
        final node = tester.getSemantics(find.byType(TextField));
        expect(node.label, label);
        expect(node.flagsCollection.isTextField, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      }
      await _pump(
        tester,
        const CatchTextField(
          label: 'Job title',
          value: 'Cook',
          onChanged: null,
        ),
      );
      final locked = tester.getSemantics(find.byType(TextField));
      expect(locked.label, 'Job title');
      expect(locked.value, 'Cook');
      expect(locked.flagsCollection.isEnabled, Tristate.isFalse);
      semantics.dispose();
    },
  );

  testWidgets('a tap on the label types; Done, Escape and a tap elsewhere '
      'leave, each once', (tester) async {
    var left = 0;
    final done = <String>[];
    await _pump(
      tester,
      Column(
        children: [
          CatchTextField(
            label: 'Name',
            value: 'Asha',
            onChanged: (_) {},
            onDone: done.add,
            onLeave: () => left++,
          ),
          const SizedBox(height: 200, child: Text('Elsewhere')),
        ],
      ),
    );
    bool typing() => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;
    final ways = <Future<void> Function()>[
      () => tester.testTextInput.receiveAction(TextInputAction.done),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tap(find.text('Elsewhere')),
    ];
    for (final (index, leave) in ways.indexed) {
      await tester.tap(find.text('Name'));
      await tester.pump();
      expect(typing(), isTrue);
      await leave();
      await tester.pump();
      expect(typing(), isFalse, reason: 'way $index');
      expect(left, index + 1);
    }
    expect(done, ['Asha']);
  });

  testWidgets('locking and unlocking a field is not leaving it', (
    tester,
  ) async {
    final changes = <int>[];
    var left = 0;
    Future<void> show({required bool locked}) => _pump(
      tester,
      Column(
        children: [
          CatchTextField(
            label: 'Name',
            value: 'Asha',
            onChanged: locked ? null : (_) {},
            onLeave: () => left++,
          ),
          // An old record may hold more than the limit allows now.
          CatchStepperField(
            title: 'Places',
            value: 12,
            min: 1,
            max: 9,
            onChanged: locked ? null : changes.add,
          ),
        ],
      ),
    );
    for (final locked in [false, true, false]) {
      await show(locked: locked);
      await tester.pump();
    }
    expect(left, 0);
    expect(changes, isEmpty);

    await tester.tap(find.text('Name'));
    await tester.pump();
    await show(locked: true);
    await tester.pump();
    expect(left, 1);
  });

  testWidgets('right to left and large text keep both ends in the box', (
    tester,
  ) async {
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: CatchStepperField(
            title: 'Places',
            value: 120,
            min: 1,
            max: 500,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final box = tester.getRect(
      find.byKey(const ValueKey('catch-field-input-box')),
    );
    final fewer = tester.getRect(find.byIcon(CatchIcons.remove));
    final more = tester.getRect(find.byIcon(CatchIcons.add));
    expect(more.left, greaterThan(box.left));
    expect(fewer.left, greaterThan(more.right));
    expect(fewer.right, lessThan(box.right));
  });

  testWidgets('the keyboard stops once at each field', (tester) async {
    await _pump(
      tester,
      Column(
        children: [
          for (final label in ['First', 'Second'])
            CatchTextField(label: label, value: '', onChanged: (_) {}),
        ],
      ),
    );
    final inputs = tester.widgetList<EditableText>(find.byType(EditableText));
    for (final input in inputs) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(input.focusNode.hasPrimaryFocus, isTrue);
    }
  });

  testWidgets('a save is said and shown, and an error takes its place', (
    tester,
  ) async {
    Widget field(CatchTextFieldStatus status, {String? error}) =>
        CatchTextField(
          label: 'Name',
          value: 'Asha',
          onChanged: (_) {},
          status: status,
          error: error,
        );
    await _pump(tester, field(CatchTextFieldStatus.idle));
    for (final (status, said, key) in [
      (CatchTextFieldStatus.saving, 'Saving', 'catch-field-status-saving'),
      (CatchTextFieldStatus.saved, 'Saved', 'catch-field-status-saved'),
    ]) {
      await _pump(tester, field(status));
      await pumpUi(tester);
      expect(tester.takeAnnouncements().map((heard) => heard.message), [said]);
      expect(find.byKey(ValueKey(key)), findsOneWidget);
    }
    await _pump(tester, field(CatchTextFieldStatus.saved, error: 'Not saved.'));
    await pumpUi(tester);
    expect(find.byKey(const ValueKey('catch-field-saved')), findsNothing);
  });

  testWidgets('a prefix and a suffix sit on the typed text', (tester) async {
    await _pump(
      tester,
      Column(
        children: [
          CatchTextField(
            label: 'Handle',
            mode: CatchTextFieldMode.handle,
            value: 'lanternlane',
            onChanged: (_) {},
          ),
          CatchNumberField(
            label: 'Distance',
            unit: 'km',
            value: 5,
            onChanged: (_) {},
          ),
        ],
      ),
    );
    double baseline(RenderBox box) =>
        box.localToGlobal(Offset.zero).dy +
        box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
    final typed = tester.allRenderObjects.whereType<RenderEditable>().toList();
    for (final (index, affix) in ['@', 'km'].indexed) {
      final text = tester.renderObject<RenderParagraph>(find.text(affix));
      expect(baseline(text), closeTo(baseline(typed[index]), 0.5));
      final style = typed[index].text!.style!;
      expect(text.text.style!.fontSize, style.fontSize, reason: affix);
      expect(text.text.style!.height, style.height, reason: affix);
    }
  });

  testWidgets('reduced motion grows the field at once', (tester) async {
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: CatchTextField(label: 'Name', value: '', onChanged: (_) {}),
      ),
    );
    expect(find.byType(AnimatedSize), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  ),
);
