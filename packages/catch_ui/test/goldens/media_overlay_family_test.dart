@Tags(['golden'])
library;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/golden_pump.dart';

void main() {
  testWidgets('the overlay lets taps through', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            height: 120,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => taps++,
                  child: const ColoredBox(color: Colors.white),
                ),
                const CatchMediaOverlay.detailHero(),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tapAt(tester.getCenter(find.byType(CatchMediaOverlay)));
    expect(taps, 1);
  });

  testWidgets('media readability preserves every production gradient', (
    tester,
  ) async {
    await matchCatchGolden(
      tester,
      'media_overlay_family',
      size: const Size(440, 200),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final overlay in [
              const CatchMediaOverlay.detailHero(),
              CatchMediaOverlay.mapChrome(base: CatchTokens.of(context).ground),
            ])
              SizedBox(
                width: 190,
                height: 160,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        CatchTokens.of(context).primary,
                        CatchTokens.of(context).surface,
                      ],
                    ),
                  ),
                  child: overlay,
                ),
              ),
          ],
        ),
      ),
    );
  }, tags: const ['golden']);
}
