import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('replacing steps renumbers and terminates the trace', (
    tester,
  ) async {
    Future<void> pump(List<CatchStepRowData> steps) => tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(body: CatchStepList(steps: steps)),
      ),
    );
    final connectors = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints?.maxWidth == CatchStroke.underline &&
          widget.color != null,
    );

    await pump(const [
      CatchStepRowData(title: 'Arrive'),
      CatchStepRowData(title: 'Meet'),
      CatchStepRowData(title: 'Follow up'),
    ]);
    expect(connectors, findsNWidgets(2));
    expect(find.text('03'), findsOneWidget);
    // A step's title is the first line of a row (`title-row`).
    final title = tester.renderObject<RenderParagraph>(find.text('Arrive'));
    expect(
      title.text.style?.fontWeight,
      GeneratedCatchTypeRoleTokens.titleRow.fontWeight,
    );
    expect(
      title.text.style?.fontSize,
      CatchPlatformTokens.typography.name.fontSize,
    );
    expect(
      tester.getTopLeft(find.text('Arrive')).dy,
      lessThan(tester.getTopLeft(find.text('Meet')).dy),
    );

    await pump(const [CatchStepRowData(title: 'Finished')]);
    expect(connectors, findsNothing);
    expect(find.text('01'), findsOneWidget);
    expect(find.text('02'), findsNothing);

    await pump(const []);
    expect(find.byType(Text), findsNothing);
    expect(connectors, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a scaled title keeps the trace beside its own row', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.dark,
        home: const Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SingleChildScrollView(
              child: SizedBox(
                width: 320,
                child: CatchStepList(
                  steps: [
                    CatchStepRowData(title: 'A longer first instruction'),
                    CatchStepRowData(title: 'The final instruction'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final title = tester.getRect(find.text('A longer first instruction'));
    final finalTitle = tester.getRect(find.text('The final instruction'));
    final number = tester.renderObject<RenderParagraph>(find.text('01'));
    final numberBoxes = number.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: 2),
    );
    expect(
      numberBoxes,
      hasLength(1),
      reason: 'An ordered-list number must stay on one visual line.',
    );
    expect(numberBoxes.single.right, lessThanOrEqualTo(number.size.width));
    expect(finalTitle.left, title.left);
    expect(finalTitle.top, greaterThan(title.bottom));
    expect(tester.takeException(), isNull);
  });
}
