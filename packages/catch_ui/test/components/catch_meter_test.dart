import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a meter reads its label and value aloud', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CatchRoot(
          child: CatchMeter(value: 19, max: 26, label: 'Checked in'),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(CatchMeter)),
      matchesSemantics(label: 'Checked in', value: '19 / 26'),
    );
  });

  testWidgets('a stack meter reads each share as a percentage', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CatchRoot(
          child: CatchMeter(
            value: 100,
            variant: CatchMeterVariant.stack,
            label: 'Where bookings came from',
            parts: [
              CatchMeterPart(label: 'Instagram bio', value: 3),
              CatchMeterPart(label: 'Direct', value: 1),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Instagram bio · 75%'), findsOneWidget);
    expect(find.text('Direct · 25%'), findsOneWidget);
  });

  testWidgets('a stack meter can count its shares, or leave the legend out', (
    tester,
  ) async {
    Widget meter(CatchMeterMode legend) => MaterialApp(
      home: CatchRoot(
        child: CatchMeter(
          value: 9,
          variant: CatchMeterVariant.stack,
          legend: legend,
          label: 'Places',
          parts: const [
            CatchMeterPart(label: 'Already in', value: 6),
            CatchMeterPart(label: 'In', value: 3),
          ],
        ),
      ),
    );
    await tester.pumpWidget(meter(CatchMeterMode.count));
    expect(find.text('Already in · 6'), findsOneWidget);
    await tester.pumpWidget(meter(CatchMeterMode.none));
    expect(find.text('Already in · 6'), findsNothing);
    // The shares are still read aloud.
    expect(
      tester.getSemantics(find.byType(CatchMeter)),
      isSemantics(label: 'Places', value: 'Already in 6, In 3'),
    );
  });

  testWidgets('a muted share shows on the ground and on a tile', (
    tester,
  ) async {
    const meter = CatchMeter(
      value: 1,
      variant: CatchMeterVariant.stack,
      label: 'Visitors',
      parts: [
        CatchMeterPart(
          label: 'Other',
          value: 1,
          color: CatchMeterPartColor.muted,
        ),
      ],
    );
    Future<Color> share({required bool tile}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            theme: CatchThemeMode.day,
            child: tile ? const CatchSurface(child: meter) : meter,
          ),
        ),
      );
      return tester
          .widget<ColoredBox>(
            find.descendant(
              of: find.byType(CatchMeter),
              matching: find.byType(ColoredBox),
            ),
          )
          .color;
    }

    final t = CatchTokens.light;
    expect(await share(tile: false), t.track);
    expect(await share(tile: true), t.switchOff);
  });
}
