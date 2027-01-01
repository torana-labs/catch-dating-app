import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the box a code is typed in draws no outline of its own behind '
      'the digits', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: CatchScreen(
          body: CatchCodeInput(
            controller: controller,
            semanticsLabel: 'Code',
            autofocus: true,
            onChanged: (_) {},
            onSubmitted: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    final box = tester.widget<InputDecorator>(find.byType(InputDecorator));
    expect(box.decoration.enabledBorder, InputBorder.none);
    expect(box.decoration.focusedBorder, InputBorder.none);
  });
}
