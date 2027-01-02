import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {double scale = 1}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Scaffold(
      body: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

void main() {
  testWidgets('each size keeps its reserved height, and more for large text', (
    tester,
  ) async {
    for (final scale in [1.0, 2.0]) {
      for (final size in CatchPageTabBarSize.values) {
        final bar = CatchPageTabBar<String>.segmented(
          selected: 'people',
          size: size,
          options: const [
            CatchOption(value: 'people', label: 'People'),
            CatchOption(value: 'forms', label: 'Forms'),
          ],
          onChanged: (_) {},
        );
        await tester.pumpWidget(_wrap(bar, scale: scale));
        await pumpFeatureUi(tester);
        expect(
          tester.getSize(find.byType(CatchPageTabBar<String>)).height,
          scale == 1
              ? bar.preferredSize.height
              : greaterThanOrEqualTo(bar.preferredSize.height),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('a disabled choice does not navigate', (tester) async {
    final changes = <String>[];
    await tester.pumpWidget(
      _wrap(
        CatchPageTabBar<String>.segmented(
          selected: 'people',
          options: const [
            CatchOption(value: 'people', label: 'People'),
            CatchOption(
              value: 'forms',
              label: 'Forms',
              enabled: false,
              disabledReason: 'No forms yet',
            ),
          ],
          onChanged: changes.add,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Forms'));
    expect(changes, isEmpty);
  });
}
