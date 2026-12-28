import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';
import '../support/tooltip_finder.dart';

void main() {
  testWidgets(
    'scrollable summary choices stay on one rail and select nullable All',
    (tester) async {
      String? selected = 'withdrawn';
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 250,
                  child: CatchChoiceInput<String?>.segmented(
                    selected: selected,
                    options: const [
                      CatchOption(value: null, label: 'All'),
                      CatchOption(value: 'submitted', label: 'Submitted'),
                      CatchOption(value: 'review', label: 'In review'),
                      CatchOption(value: 'withdrawn', label: 'Withdrawn'),
                    ],
                    variant: CatchChoiceInputVariant.summary,
                    scrollable: true,
                    contractExemption:
                        'Test of nullable selection and horizontal summary geometry.',
                    onChanged: (value) => update(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getTopLeft(find.text('All')).dy,
        tester.getTopLeft(find.text('Withdrawn')).dy,
      );
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      await tester.tap(find.text('All'));
      await tester.pump();
      expect(selected, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'legacy full-band declarations still require a proven paint extent',
    (tester) async {
      const key = ValueKey('unowned-full-band');
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.dark,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: CatchFieldGeometryScope(
                gutterOwnership: CatchFieldGeometryScopeMode.container,
                interactionShape: CatchFieldGeometryScopeVariant.fullBleedBand,
                child: CatchFieldSurface(
                  pressedOverlayKey: key,
                  states: {WidgetState.hovered},
                  child: SizedBox(height: 60, width: double.infinity),
                ),
              ),
            ),
          ),
        ),
      );
      final paint = tester.widget<AnimatedContainer>(find.byKey(key));
      final decoration = paint.decoration! as BoxDecoration;
      expect(decoration.borderRadius, isNotNull);
      expect(decoration.borderRadius, isNot(BorderRadius.zero));
      expect(tester.takeException(), isNull);
    },
  );
}
