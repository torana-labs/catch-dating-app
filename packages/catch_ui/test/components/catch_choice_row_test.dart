import 'dart:ui' show CheckedState, Tristate;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Widget _app(Widget child, {double scale = 1}) => MaterialApp(
  theme: CatchTheme.light,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Scaffold(body: SizedBox(width: 320, child: child)),
  ),
);

void main() {
  testWidgets('a locked question fades what was not chosen, never the choice', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CatchSection(
          title: 'Who can find it',
          footer: const CatchText('This event is over.'),
          children: [
            for (final title in ['Everyone', 'Only your team'])
              CatchChoiceRow(
                title: title,
                selected: title == 'Everyone',
                contractExemption: 'A kit test.',
                onTap: null,
              ),
          ],
        ),
      ),
    );

    double opacityOf(String title) => tester
        .widgetList<Opacity>(
          find.ancestor(of: find.text(title), matching: find.byType(Opacity)),
        )
        .fold(1, (all, layer) => all * layer.opacity);
    expect(opacityOf('Everyone'), 1);
    expect(opacityOf('Only your team'), CatchOpacity.disabledControl);
    expect(opacityOf('This event is over.'), 1);
  });

  testWidgets('the whole row is one checked target, by touch and by key', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      var selected = false;
      var enabled = true;
      var calls = 0;
      late StateSetter rebuild;
      const key = ValueKey('answer');
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return CatchChoiceRow(
                key: key,
                title: 'Invite only',
                support: 'Use the invitation code.',
                selected: selected,
                contractExemption: 'A kit test.',
                onTap: enabled ? () => calls++ : null,
              );
            },
          ),
        ),
      );
      final row = find.bySemanticsLabel(RegExp('^Invite only'));
      var data = tester.getSemantics(row).getSemanticsData();
      expect(data.label, contains('Use the invitation code.'));
      expect(data.flagsCollection.isChecked, CheckedState.isFalse);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(calls, 1);
      await tester.tap(find.text('Use the invitation code.'));
      expect(calls, 2);
      rebuild(() {
        selected = true;
        enabled = false;
      });
      await pumpUi(tester);
      data = tester.getSemantics(row).getSemanticsData();
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
      expect(data.flagsCollection.isEnabled, isNot(Tristate.isTrue));
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      await tester.tapAt(
        tester.getCenter(find.text('Use the invitation code.')),
      );
      expect(calls, 2);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('a long answer wraps inside one full-width target', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        CatchChoiceRow(
          title: 'A choice requiring an explanation',
          support: 'All of this supporting copy selects the same option.',
          selected: false,
          contractExemption: 'A kit test.',
          onTap: () => calls++,
        ),
        scale: 2,
      ),
    );
    final target = tester.getRect(find.byType(CatchChoiceRow));
    expect(target.width, 320);
    final support = find.text(
      'All of this supporting copy selects the same option.',
    );
    expect(target.contains(tester.getRect(support).bottomRight), isTrue);
    await tester.tap(find.text('A choice requiring an explanation'));
    await tester.tap(support);
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picking another answer ticks; tapping the same one does not', (
    tester,
  ) async {
    final ticks = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            for (final selected in [true, false])
              CatchChoiceRow(
                title: selected ? 'Chosen' : 'Other',
                selected: selected,
                contractExemption: 'A kit test.',
                onTap: () {},
              ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Chosen'));
    expect(ticks, isEmpty);
    await tester.tap(find.text('Other'));
    expect(ticks, hasLength(1));
  });
}
