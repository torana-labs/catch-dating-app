import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _labels = ['Now', 'Guests', 'Scores'];
const _far = Offset(0, 300);

/// The control as a caller holds it. [refuses] keeps the old value.
class _Host extends StatefulWidget {
  const _Host({required this.picks, this.refuses = false, this.position});

  final List<int> picks;
  final bool refuses;
  final ValueListenable<double>? position;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => CatchPageTabBar<int>.segmented(
    selected: _selected,
    label: 'Show',
    position: widget.position,
    options: [
      for (final (at, label) in _labels.indexed)
        CatchOption(value: at, label: label),
    ],
    onChanged: (value) {
      widget.picks.add(value);
      if (!widget.refuses) setState(() => _selected = value);
    },
  );
}

void main() {
  late List<int> picks;
  late int ticks;

  setUp(() {
    picks = [];
    ticks = 0;
  });

  Future<void> pump(
    WidgetTester tester, {
    bool refuses = false,
    ValueListenable<double>? position,
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks++;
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
      MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: CatchRoot(
            theme: CatchThemeMode.day,
            child: Center(
              child: SizedBox(
                width: 360,
                child: _Host(
                  picks: picks,
                  refuses: refuses,
                  position: position,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final pill = find.byKey(const ValueKey('catch_segmented.pill'));
  Offset item(WidgetTester tester, int at) =>
      tester.getCenter(find.text(_labels[at]));
  void expectPillOn(WidgetTester tester, int at) => expect(
    tester.getCenter(pill).dx,
    moreOrLessEquals(item(tester, at).dx, epsilon: 1),
  );

  for (final direction in TextDirection.values) {
    testWidgets('a finger carries the pill, ticks at each item and picks where '
        'it lets go, ${direction.name}', (tester) async {
      await pump(tester, direction: direction);
      final finger = await tester.startGesture(item(tester, 0));
      await finger.moveTo(item(tester, 1));
      await tester.pumpAndSettle();
      expectPillOn(tester, 1);
      expect(ticks, 1);
      expect(picks, isEmpty, reason: 'nothing is picked yet');

      await finger.moveTo(item(tester, 2));
      await tester.pumpAndSettle();
      await finger.up();
      await tester.pumpAndSettle();
      expectPillOn(tester, 2);
      expect(ticks, 2);
      expect(picks, [2]);
    });
  }

  testWidgets('letting go away from the track changes nothing', (tester) async {
    await pump(tester);
    final finger = await tester.startGesture(item(tester, 0));
    await finger.moveTo(item(tester, 1));
    await finger.moveTo(item(tester, 1) + _far);
    await finger.up();
    await tester.pumpAndSettle();
    expectPillOn(tester, 0);
    expect(picks, isEmpty);
  });

  testWidgets('the pill goes back when the caller keeps its value', (
    tester,
  ) async {
    await pump(tester, refuses: true);
    final finger = await tester.startGesture(item(tester, 0));
    await finger.moveTo(item(tester, 2));
    await finger.up();
    await tester.pumpAndSettle();
    expect(picks, [2]);
    expectPillOn(tester, 0);
  });

  testWidgets('a pill that follows a page waits where it was dropped', (
    tester,
  ) async {
    final page = ValueNotifier<double>(0);
    addTearDown(page.dispose);
    await pump(tester, position: page);
    final finger = await tester.startGesture(item(tester, 0));
    await finger.moveTo(item(tester, 2));
    await finger.up();
    for (final at in [0.4, 1.2, 2.0]) {
      page.value = at;
      await tester.pumpAndSettle();
      expectPillOn(tester, 2);
    }
    // It has caught up, so it leads again.
    page.value = 1;
    await tester.pumpAndSettle();
    expectPillOn(tester, 1);
  });

  testWidgets('a tap ticks only when it changes something', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Now'));
    expect(ticks, 0);
    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    expect((ticks, picks.last), (1, 2));
  });

  testWidgets('a screen reader hears which item of how many, and can pick it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final guests = find.semantics.byLabel('Guests');
    expect(
      guests,
      isSemantics(
        label: 'Guests',
        value: 'Tab 2 of 3',
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    tester.semantics.tap(guests);
    await tester.pumpAndSettle();
    expect(picks, [1]);
    expect(guests, isSemantics(isSelected: true));
    semantics.dispose();
  });

  testWidgets('the keyboard reaches and picks an item', (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(picks, [1]);
  });
}
