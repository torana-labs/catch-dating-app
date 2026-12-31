import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _title = 'The Long Monsoon Trivia Championship and Late Supper';
const _place = 'The Harbour Line Quizzers · Lantern Lane Tavern · 800 m away';

void main() {
  for (final variant in [
    CatchEventCardVariant.cover,
    CatchEventCardVariant.compact,
  ]) {
    for (final (scale, lines) in [(1.0, 2), (2.0, null)]) {
      testWidgets('${variant.name} shows who, where and how far at $scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 240,
                    child: CatchEventCard(
                      variant: variant,
                      format: CatchFormat.games,
                      title: _title,
                      place: _place,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.widget<Text>(find.text(_place)).maxLines, lines);
        if (scale > 1) {
          expect(tester.widget<Text>(find.text(_title)).maxLines, isNull);
        }
      });
    }
  }
}
