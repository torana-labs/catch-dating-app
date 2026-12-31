import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/tooltip_finder.dart';

void main() {
  testWidgets(
    'picks a day, refuses one before min or after max, and steps months',
    (tester) async {
      final picked = <DateTime>[];
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            child: CatchCalendar(
              label: 'Pick a date',
              month: DateTime(2026, 11),
              min: DateTime(2026, 11, 5),
              max: DateTime(2026, 11, 20),
              onChanged: picked.add,
            ),
          ),
        ),
      );
      expect(find.text('November 2026'), findsOneWidget);
      await tester.tap(find.text('3'));
      await tester.tap(find.text('21'));
      await tester.tap(find.text('12'));
      expect(picked, [DateTime(2026, 11, 12)]);
      await tester.tap(findByTooltip('Next month'));
      await tester.pump();
      expect(find.text('December 2026'), findsOneWidget);
    },
  );

  testWidgets('a contained sheet reads its kicker and title', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CatchRoot(
          child: CatchSheet.contained(
            kicker: 'Checked in',
            title: 'Dev Patel',
            tone: CatchSheetTone.success,
            scrim: false,
            child: Text('2 places'),
          ),
        ),
      ),
    );
    expect(find.text('Checked in'), findsOneWidget);
    expect(find.text('Dev Patel'), findsOneWidget);
    expect(find.byType(CatchSheetDragIndicator), findsNothing);
  });
}
