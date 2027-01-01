import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('disabled shell leaves nested control enablement with caller', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _host(
        CatchControlSurface(
          enabled: false,
          child: TextButton(
            onPressed: () => calls++,
            child: const Text('Nested action'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Nested action'));
    expect(calls, 1);
  });
}
