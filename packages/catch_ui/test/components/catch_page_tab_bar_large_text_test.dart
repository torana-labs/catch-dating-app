import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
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
}
