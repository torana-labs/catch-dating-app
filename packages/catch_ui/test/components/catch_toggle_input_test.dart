import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _phones = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

final _switch = find.byType(CatchToggleInput);

/// What a part of a control needs against the color beside it (WCAG 1.4.11).
final Matcher _visible = greaterThanOrEqualTo(3);

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// The switch over a value it does not hold itself, as every screen uses it.
Future<List<bool>> _pump(
  WidgetTester tester, {
  bool value = false,
  bool enabled = true,
}) async {
  final values = <bool>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: Center(
          child: StatefulBuilder(
            builder: (context, setState) => CatchToggleInput(
              value: values.isEmpty ? value : values.last,
              semanticLabel: 'Reminders',
              onChanged: enabled
                  ? (next) => setState(() => values.add(next))
                  : null,
            ),
          ),
        ),
      ),
    ),
  );
  return values;
}

/// What the phone was asked to play.
List<Object?> _haptics(WidgetTester tester) {
  final played = <Object?>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') played.add(call.arguments);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return played;
}

void main() {
  testWidgets("it is the phone's own switch, in one size", (tester) async {
    await _pump(tester);
    final apple = defaultTargetPlatform == TargetPlatform.iOS;
    expect(find.byType(apple ? CupertinoSwitch : Switch), findsOneWidget);
    // As wide as its track, so the track ends where its row does.
    expect(
      tester.getSize(_switch),
      Size(apple ? 51 : 52, CatchPlatformTokens.minimumInteractiveExtent),
    );
  }, variant: _phones);

  testWidgets('off, the dot and the outline stand out on Android', (
    tester,
  ) async {
    await _pump(tester);
    final control = tester.widget<Switch>(find.byType(Switch));
    const off = <WidgetState>{};
    final track = control.trackColor!.resolve(off)!;
    expect(_contrast(control.thumbColor!.resolve(off)!, track), _visible);
    expect(
      _contrast(control.trackOutlineColor!.resolve(off)!, track),
      _visible,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('it needs nothing around it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Center(child: CatchToggleInput(value: true, onChanged: (_) {})),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(_switch, findsOneWidget);
  }, variant: _phones);

  testWidgets('a tap on the words of its row ticks as the switch does', (
    tester,
  ) async {
    final played = _haptics(tester);
    final values = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: CatchSettingRow(
            title: 'Reminders',
            value: false,
            onChanged: values.add,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Reminders'));
    await pumpUi(tester);
    expect(values, [true]);
    expect(played, hasLength(1));
  }, variant: _phones);

  testWidgets('a tap, a drag and the keyboard each change it once, with one '
      'tick', (tester) async {
    final played = _haptics(tester);
    final values = await _pump(tester);

    await tester.tap(_switch);
    await pumpUi(tester);
    expect(values, [true]);

    // The iPhone's switch changes once the finger is most of the way across.
    await tester.drag(_switch, const Offset(-60, 0));
    await pumpUi(tester);
    expect(values, [true, false]);

    // Above the track, where a finger still lands on it.
    await tester.tapAt(tester.getTopLeft(_switch) + const Offset(25, 1));
    await pumpUi(tester);
    expect(values, [true, false, true]);
    expect(played, hasLength(3));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await pumpUi(tester);
    expect(values, [true, false, true, false]);
  }, variant: _phones);

  testWidgets('it does nothing while it cannot change', (tester) async {
    final played = _haptics(tester);
    final values = await _pump(tester, value: true, enabled: false);
    await tester.tap(_switch);
    await tester.drag(_switch, const Offset(-60, 0));
    await pumpUi(tester);
    expect(values, isEmpty);
    expect(played, isEmpty);
  }, variant: _phones);

  testWidgets('a screen reader hears one switch with its name and state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, value: true);
    expect(
      tester.getSemantics(_switch),
      matchesSemantics(
        label: 'Reminders',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: defaultTargetPlatform == TargetPlatform.android,
      ),
    );
    semantics.dispose();
  }, variant: _phones);
}
