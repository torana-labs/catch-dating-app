import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('new indicator accepts caller-owned accessible meaning', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: const Scaffold(
          body: CatchStatusIndicator(
            size: CatchSpacing.s2,
            semanticsLabel: 'Nouvelle rencontre',
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Nouvelle rencontre'), findsOneWidget);
    expect(find.byType(CatchStatusIndicator), findsOneWidget);
  });
}
