import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    "a photo has a tile's corners where it sits",
    (tester) async {
      Future<BorderRadiusGeometry> cornersOf(Widget page) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: Scaffold(body: SizedBox.square(dimension: 200, child: page)),
          ),
        );
        return tester
            .widget<ClipRRect>(
              find.descendant(
                of: find.byType(CatchPosterImage),
                matching: find.byType(ClipRRect),
              ),
            )
            .borderRadius;
      }

      const photo = CatchPosterImage(media: SizedBox.expand());
      final android = defaultTargetPlatform == TargetPlatform.android;
      expect(
        await cornersOf(photo),
        BorderRadius.circular(android ? CatchRadius.md : CatchRadius.lg),
      );
      expect(
        await cornersOf(const CatchSurface(child: photo)),
        BorderRadius.circular(CatchRadius.md),
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
}
