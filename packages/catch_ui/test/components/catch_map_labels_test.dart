import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _name = 'The Copperleaf Garden Terrace';

void main() {
  for (final (scale, direction) in [
    (1.0, TextDirection.ltr),
    (1.0, TextDirection.rtl),
    (2.0, TextDirection.ltr),
  ]) {
    testWidgets('a label stays on the map and its dot on the place, '
        '$scale ${direction.name}', (tester) async {
      for (final x in [0.0, 20.0, 50.0, 80.0, 100.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                textDirection: direction,
                child: Center(
                  child: SizedBox(
                    width: 346,
                    child: CatchMap(
                      label: 'Map',
                      pins: [CatchMapPin(x: x, y: 50, label: _name)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final map = tester.getRect(find.byType(CatchMap));
        final label = tester.getRect(find.text(_name));
        expect(label.left, greaterThanOrEqualTo(map.left), reason: 'at $x');
        expect(label.right, lessThanOrEqualTo(map.right), reason: 'at $x');
        final marker = tester.getRect(find.byType(CatchMapMarker));
        final anchor = CatchMapMarker.anchorX(selected: false);
        expect(
          x > 50 ? marker.right - anchor : marker.left + anchor,
          moreOrLessEquals(map.left + map.width * x / 100, epsilon: 0.5),
          reason: 'at $x',
        );
      }
    });
  }
}
