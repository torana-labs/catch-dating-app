import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Future<void> _pump(
  WidgetTester tester, {
  required double textScale,
  required bool fill,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: Align(
            alignment: Alignment.topLeft,
            child: CatchPageTabBar<int>.segmented(
              selected: 0,
              size: CatchPageTabBarSize.sm,
              fill: fill,
              onChanged: (_) {},
              options: const [
                CatchOption(value: 0, label: 'Booked', count: 6),
                CatchOption(value: 1, label: 'Asked', count: 0),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await pumpUi(tester);
}

void main() {
  for (final fill in [true, false]) {
    testWidgets('large text is never taller than the track, fill: $fill', (
      tester,
    ) async {
      final bar = find.byType(CatchPageTabBar<int>);
      await _pump(tester, textScale: 1, fill: fill);
      expect(tester.getSize(bar).height, CatchPageTabBarSize.sm.extent);

      await _pump(tester, textScale: 3, fill: fill);
      final label = tester.getRect(find.text('Booked'));
      final track = tester.getRect(bar);
      expect(label.top, greaterThanOrEqualTo(track.top));
      expect(label.bottom, lessThanOrEqualTo(track.bottom));
      // The label keeps its own line height: the track grew for it.
      expect(label.height, greaterThan(CatchPageTabBarSize.sm.extent));
    });
  }

  const two = ['Not checked in', 'Came'];
  const three = ['Everyone', 'Not checked in', 'Came'];
  const four = ['Never', 'Once', 'Often', 'Always'];
  for (final labels in [two, three, four]) {
    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('${labels.length} labels stay one size at $scale', (
        tester,
      ) async {
        await _pumpWords(tester, labels: labels, textScale: scale, width: 358);
        expect(find.byType(FittedBox), findsNothing);
        final track = tester.getRect(find.byType(CatchPageTabBar<int>));
        final sizes = <double?>{};
        for (final label in labels) {
          final text = tester.renderObject<RenderParagraph>(find.text(label));
          sizes.add(text.textScaler.scale(text.text.style!.fontSize!));
          // Whole words, inside the track.
          expect(text.size.width, greaterThanOrEqualTo(_longestWord(text)));
          final place = tester.getRect(find.text(label));
          expect(track.expandToInclude(place), track);
        }
        expect(sizes, hasLength(1));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('nothing is on until someone chooses', (tester) async {
    final semantics = tester.ensureSemantics();
    final changes = <int>[];
    await _pumpWords(
      tester,
      labels: four,
      textScale: 1,
      width: 358,
      selected: null,
      onChanged: changes.add,
    );
    const pill = ValueKey<String>('catch_segmented.pill');
    expect(find.byKey(pill), findsNothing);
    for (final label in four) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, isSelected: false),
      );
    }
    await tester.tap(find.text('Often'));
    expect(changes, [2]);

    await _pumpWords(
      tester,
      labels: four,
      textScale: 1,
      width: 358,
      selected: 2,
    );
    expect(
      tester.getRect(find.byKey(pill)).center.dx,
      closeTo(tester.getCenter(find.text('Often')).dx, 1),
    );
    semantics.dispose();
  });

  testWidgets('a label that does not fit takes a second line', (tester) async {
    await _pumpWords(
      tester,
      labels: const ['Not checked in', 'Checked in'],
      textScale: 1.6,
      width: 560,
    );
    final long = tester.getRect(find.text('Not checked in'));
    final short = tester.getRect(find.text('Checked in'));
    expect(long.height, closeTo(short.height * 2, 1));
    expect(long.center.dy, closeTo(short.center.dy, 1), reason: 'one row');
  });

  testWidgets('where a word would be cut the items stand one under another', (
    tester,
  ) async {
    final changes = <int>[];
    await _pumpWords(
      tester,
      labels: three,
      textScale: 2,
      width: 288,
      onChanged: changes.add,
    );
    final track = tester.getRect(find.byType(CatchPageTabBar<int>));
    final pill = tester.getRect(
      find.byKey(const ValueKey<String>('catch_segmented.pill')),
    );
    expect(pill.width, closeTo(track.width, 8));
    expect(
      tester.getRect(find.text('Not checked in')).top,
      greaterThan(tester.getRect(find.text('Everyone')).bottom),
    );
    expect(
      tester.getRect(find.text('Came')).top,
      greaterThan(tester.getRect(find.text('Not checked in')).bottom),
    );
    await tester.tap(find.text('Came'));
    expect(changes, [2]);
  });

  testWidgets('four options stand two by two, and the pill visits each', (
    tester,
  ) async {
    final position = ValueNotifier<double>(0);
    addTearDown(position.dispose);
    final changes = <int>[];
    await _pumpWords(
      tester,
      labels: four,
      textScale: 2,
      width: 400,
      position: position,
      onChanged: changes.add,
    );
    final at = [for (final label in four) tester.getCenter(find.text(label))];
    expect(at[0].dy, at[1].dy);
    expect(at[2].dy, at[3].dy);
    expect(at[2].dy, greaterThan(at[0].dy));
    expect(at[2].dx, closeTo(at[0].dx, 1));
    expect(at[3].dx, closeTo(at[1].dx, 1));
    final pill = find.byKey(const ValueKey<String>('catch_segmented.pill'));
    for (var i = 0; i < four.length; i++) {
      position.value = i.toDouble();
      await tester.pump();
      expect(tester.getCenter(pill).dx, closeTo(at[i].dx, 1));
      expect(tester.getCenter(pill).dy, closeTo(at[i].dy, 1));
    }
    // From the end of one line to the start of the next.
    position.value = 1.5;
    await tester.pump();
    expect(tester.getCenter(pill).dy, closeTo((at[1].dy + at[2].dy) / 2, 1));
    expect(tester.takeException(), isNull);
    position.value = 3;
    await tester.pump();
    await tester.tap(find.text('Often'));
    expect(changes, [2]);
  });

  testWidgets('a followed position moves a stacked pill down', (tester) async {
    final position = ValueNotifier<double>(0);
    addTearDown(position.dispose);
    await _pumpWords(
      tester,
      labels: three,
      textScale: 2,
      width: 288,
      position: position,
    );
    final pill = find.byKey(const ValueKey<String>('catch_segmented.pill'));
    final first = tester.getRect(pill);
    position.value = 1;
    await tester.pump();
    final second = tester.getRect(pill);
    position.value = .5;
    await tester.pump();
    expect(second.top, greaterThan(first.top));
    expect(
      tester.getRect(pill).top,
      closeTo((first.top + second.top) / 2, .01),
    );
    expect(second.left, first.left);
  });
}

double _longestWord(RenderParagraph text) {
  final painter = TextPainter(
    text: text.text,
    textDirection: TextDirection.ltr,
    textScaler: text.textScaler,
  )..layout();
  final width = painter.minIntrinsicWidth;
  painter.dispose();
  return width;
}

Future<void> _pumpWords(
  WidgetTester tester, {
  required List<String> labels,
  required double textScale,
  required double width,
  int? selected = 0,
  ValueChanged<int>? onChanged,
  ValueListenable<double>? position,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: CatchPageTabBar<int>.segmented(
                selected: selected,
                onChanged: onChanged ?? (_) {},
                position: position,
                options: [
                  for (final (i, label) in labels.indexed)
                    CatchOption(value: i, label: label),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await pumpUi(tester);
}
