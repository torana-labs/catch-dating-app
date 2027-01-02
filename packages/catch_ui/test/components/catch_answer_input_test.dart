import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _replies = [
  CatchOption(value: 'yes', label: 'Yes', semanticLabel: 'Meera says yes'),
  CatchOption(value: 'maybe', label: 'Maybe'),
  CatchOption(value: 'no', label: 'No'),
];

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 340,
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: CatchRoot(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  ),
);

Key _key(Object value) => ValueKey('answer-$value');

Finder _face(Object value) => find.descendant(
  of: find.byKey(_key(value)),
  matching: find.byKey(const ValueKey('catch_button.face')),
);

Color? _fill(WidgetTester tester, Object value) =>
    (tester.widget<DecoratedBox>(_face(value)).decoration as BoxDecoration)
        .color;

double _opacity(WidgetTester tester, Object value) => tester
    .widget<AnimatedOpacity>(
      find.descendant(
        of: find.byKey(_key(value)),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

void main() {
  testWidgets('buttons share the width, 36 tall with a 44 tap area', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchAnswerInput<String>(
        options: _replies,
        value: 'maybe',
        onChanged: (_) {},
        optionKeyBuilder: _key,
      ),
    );
    final faces = [for (final o in _replies) tester.getRect(_face(o.value))];
    expect(faces.map((face) => face.width), everyElement(108));
    expect(faces.map((face) => face.height), everyElement(36));
    expect(faces[1].left - faces[0].right, 8);
    expect(faces[2].right, 340);
    expect(tester.getSize(find.byKey(_key('yes'))).height, 44);
    final t = CatchTokens.light;
    expect(_fill(tester, 'maybe'), t.ink);
    expect(_fill(tester, 'yes'), t.tile);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('labels that do not fit go two to a line, 8 apart', (
    tester,
  ) async {
    const options = [
      CatchOption(value: 1, label: 'Arrived'),
      CatchOption(value: 2, label: 'Not yet'),
      CatchOption(value: 3, label: 'Running'),
    ];
    for (final scale in [1.0, 2.0]) {
      await _pump(
        tester,
        CatchAnswerInput<int>(
          options: options,
          value: null,
          onChanged: (_) {},
          optionKeyBuilder: _key,
        ),
        width: 280 * scale,
        textScale: scale,
      );
      final faces = [for (final o in options) tester.getRect(_face(o.value))];
      expect(faces[1].top, faces[0].top, reason: '$scale');
      expect(faces[2].left, faces[0].left, reason: '$scale');
      expect(faces[2].top - faces[0].bottom, 8, reason: '$scale');
      expect(faces.map((face) => face.size).toSet(), hasLength(1));
      for (final option in options) {
        final text = tester.getRect(find.text(option.label));
        final face = tester.getRect(_face(option.value));
        expect(face.contains(text.topLeft), isTrue, reason: option.label);
        expect(face.contains(text.bottomRight), isTrue, reason: option.label);
      }
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a word is never cut, so large text may take a line each', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchAnswerInput<int>(
        options: const [
          CatchOption(value: 1, label: 'Unconfirmed'),
          CatchOption(value: 2, label: 'Confirmed'),
        ],
        value: 1,
        onChanged: (_) {},
        optionKeyBuilder: _key,
      ),
      width: 300,
      textScale: 2,
    );
    expect(tester.getRect(_face(1)).width, 300);
    expect(
      tester.getRect(_face(2)).top,
      greaterThan(tester.getRect(_face(1)).bottom),
    );
  });

  testWidgets('pressing answers; the given answer does what the page says', (
    tester,
  ) async {
    final answers = <String>[];
    var again = 0;
    Future<void> pump({VoidCallback? onGivenPressed}) => _pump(
      tester,
      CatchAnswerInput<String>(
        options: _replies,
        value: 'maybe',
        onChanged: answers.add,
        onGivenPressed: onGivenPressed,
        optionKeyBuilder: _key,
      ),
    );
    await pump();
    await tester.tap(find.byKey(_key('no')));
    await tester.tap(find.byKey(_key('maybe')));
    expect(answers, ['no']);
    await pump(onGivenPressed: () => again++);
    await tester.tap(find.byKey(_key('maybe')));
    expect(answers, ['no']);
    expect(again, 1);
  });

  testWidgets('locked, the given answer stays clear and the others fade', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchAnswerInput<String>(
        options: _replies,
        value: 'yes',
        onChanged: null,
        optionKeyBuilder: _key,
      ),
    );
    expect(_opacity(tester, 'yes'), 1);
    expect(_opacity(tester, 'no'), lessThan(1));
  });

  testWidgets('a screen reader hears each option and which one is given', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CatchAnswerInput<String>(
        options: _replies,
        value: 'yes',
        onChanged: (_) {},
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Meera says yes')),
      isSemantics(
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        isEnabled: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Maybe')),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('in a row an answer, or a press beside it, never opens the row', (
    tester,
  ) async {
    final answers = <bool>[];
    var opened = 0;
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Meera Joshi',
        onTap: () => opened++,
        end: CatchRowEndAnswer(
          options: const [
            CatchOption(value: true, label: 'Came'),
            CatchOption(value: false, label: 'Gone'),
          ],
          value: true,
          onChanged: answers.add,
          optionKeyBuilder: _key,
        ),
      ),
    );
    await tester.tap(find.byKey(_key(false)));
    await tester.tap(find.byKey(_key(true)));
    await tester.tapAt(
      tester.getRect(_face(true)).centerRight + const Offset(4, 0),
    );
    expect(answers, [false]);
    expect(opened, 0);
    await tester.tap(find.text('Meera Joshi'));
    expect(opened, 1);
  });
}
