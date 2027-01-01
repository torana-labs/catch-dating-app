import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> _fits(
  WidgetTester tester,
  List<String> labels, {
  double width = 600,
  double textScale = 1,
}) async {
  late bool result;
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Center(
            child: SizedBox(
              width: width,
              child: CatchSectionColumnsLayout(
                labels: labels,
                builder: (context, fits) {
                  result = fits;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return result;
}

void main() {
  testWidgets('says whether every label fits over its column', (tester) async {
    const three = ['Lunch', 'Dinner', 'Brunch'];
    expect(await _fits(tester, three), isTrue);
    expect(await _fits(tester, three, width: 120), isFalse);
    expect(await _fits(tester, three, textScale: 3), isFalse);
    // One long label is enough to need words.
    expect(
      await _fits(tester, [...three, 'Welcome drinks by the lake']),
      isFalse,
    );
    expect(await _fits(tester, const [], width: 10), isTrue);
  });
}
