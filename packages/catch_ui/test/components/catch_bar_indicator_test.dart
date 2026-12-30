import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a bar shows its written value, or the number without one', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody(
              child: CatchBarIndicator.chart(
                label: 'Sales by month',
                bars: [
                  CatchBarIndicatorBar(
                    label: 'Nov',
                    value: 61000000,
                    valueLabel: '₹6.1L',
                  ),
                  CatchBarIndicatorBar(label: 'Dec', value: 37),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('₹6.1L'), findsOneWidget);
    expect(find.text('61000000'), findsNothing);
    expect(find.text('37'), findsOneWidget);
  });
}
