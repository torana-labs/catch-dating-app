import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget screen(CatchField field) => MaterialApp(
    theme: AppTheme.light,
    home: CatchScreen.fixed(body: CatchSection.rows(children: [field])),
  );

  testWidgets('person facts do not imply an action', (tester) async {
    await tester.pumpWidget(
      screen(
        const CatchField.read(
          content: CatchPersonLayout(
            name: 'Taylor',
            supportingText: '5:20 /km',
            context: 'Sundowner 5K',
          ),
        ),
      ),
    );
    expect(find.text('Taylor'), findsOneWidget);
    expect(find.text('5:20 /km'), findsOneWidget);
    expect(find.text('Sundowner 5K'), findsOneWidget);
    expect(find.byIcon(CatchIcons.disclosure), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.button == true,
      ),
      findsNothing,
    );
  });
}
