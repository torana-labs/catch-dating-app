import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('constrained route reserves height from its actual title lane', (
    tester,
  ) async {
    const bodyKey = ValueKey('narrow-route-body');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MediaQuery(
          data: MediaQueryData(
            size: Size(800, 600),
            textScaler: TextScaler.linear(2),
          ),
          child: Center(
            child: SizedBox(
              width: 360,
              height: 600,
              child: CatchRoot(
                child: CatchScreen.fixed(
                  topBar: CatchTopBar(
                    variant: CatchTopBarVariant.tool,
                    title: 'Edge-owned route',
                  ),
                  body: SizedBox.expand(key: bodyKey),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final bar = tester.getRect(find.byType(CatchTopBar));
    expect(bar.width, 360);
    expect(tester.getRect(find.byKey(bodyKey)).top, bar.bottom);
  });
}
