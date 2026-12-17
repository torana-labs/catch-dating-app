@Tags(['golden'])
library;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('wordmark contracts at scale $scale', (tester) async {
      await matchCatchGolden(
        tester,
        'wordmark_family@$scale',
        textScale: scale,
        size: const Size(440, 360),
        builder: (context) => const Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              // On its own, at the bar size and at a display size.
              CatchWordmark(label: 'Lantern'),
              CatchWordmark(label: 'Lantern', fontSize: 48),
              // With the product line, beside text on one baseline.
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 12,
                children: [
                  CatchWordmark(label: 'Lantern', subBrand: 'Host'),
                  CatchText('Events', variant: CatchTextVariant.titleBar),
                ],
              ),
              // Squeezed: it shrinks to fit rather than clip.
              SizedBox(
                width: 120,
                child: CatchWordmark(label: 'Lantern', subBrand: 'Host'),
              ),
            ],
          ),
        ),
      );
    }, tags: const ['golden']);
  }
}
