import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _counts = [
  CatchMetricValue(value: '26', label: 'Booked'),
  CatchMetricValue(value: '4', label: 'Waitlist'),
  CatchMetricValue(value: '9', label: 'New faces'),
];

Future<void> _pump(
  WidgetTester tester, {
  required int count,
  required double width,
  double textScale = 1,
  List<CatchPersonAvatarItem> people = const [],
}) => tester.pumpWidget(
  MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: CatchRoot(
        child: Material(
          child: SingleChildScrollView(
            child: UnconstrainedBox(
              child: SizedBox(
                width: width,
                child: CatchEventCard(
                  format: CatchFormat.run,
                  formatLabel: 'Social run',
                  when: 'Tonight 6:30 PM',
                  title: 'Tuesday Sunset Run',
                  counts: _counts.take(count).toList(),
                  people: people,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

List<Rect> _boxes(WidgetTester tester) => [
  for (final element in find.byType(CatchMetricTile).evaluate())
    tester.getRect(find.byWidget(element.widget)),
];

void main() {
  for (final width in [320.0, 390.0]) {
    for (final count in [1, 2, 3]) {
      testWidgets('$count numbers share the card equally at $width px', (
        tester,
      ) async {
        await _pump(tester, count: count, width: width);
        expect(tester.takeException(), isNull);
        final boxes = _boxes(tester);
        expect(boxes, hasLength(count));
        final content = tester.getRect(find.text('Tuesday Sunset Run'));
        var start = content.left;
        for (final box in boxes) {
          expect(box.left, moreOrLessEquals(start));
          expect(
            box.width,
            moreOrLessEquals(
              (width -
                      (content.left -
                              tester
                                  .getRect(find.byType(CatchEventCard))
                                  .left) *
                          2 -
                      CatchSpacing.s2 * (count - 1)) /
                  count,
            ),
          );
          expect((box.top, box.height), (boxes.first.top, boxes.first.height));
          start = box.right + CatchSpacing.s2;
        }
      });
    }
  }

  testWidgets('a label sits above its number', (tester) async {
    await _pump(tester, count: 3, width: 320);
    expect(
      tester.getRect(find.text('Booked')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('26')).top),
    );
  });

  testWidgets('the numbers stack at double text', (tester) async {
    await _pump(tester, count: 3, width: 320, textScale: 2);
    expect(tester.takeException(), isNull);
    final [booked, waitlist, _] = _boxes(tester);
    expect(waitlist.top, greaterThan(booked.bottom));
    expect(waitlist.width, booked.width);
  });

  testWidgets('people sit on a line of their own under the numbers', (
    tester,
  ) async {
    await _pump(
      tester,
      count: 2,
      width: 320,
      people: const [
        CatchPersonAvatarItem(name: 'Ishaan Rao'),
        CatchPersonAvatarItem(name: 'Zoya Khan'),
      ],
    );
    final faces = tester.getRect(find.byType(CatchAvatarRow));
    for (final box in _boxes(tester)) {
      expect(faces.top, greaterThan(box.bottom));
    }
  });
}
