import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a locked group fades what was not chosen, never the choice', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              for (final title in ['Everyone', 'Only your team'])
                CatchChoiceTile.system(
                  title: title,
                  variant: CatchChoiceTileVariant.row,
                  selected: title == 'Everyone',
                  onTap: null,
                ),
            ],
          ),
        ),
      ),
    );

    double opacityOf(String title) => tester
        .widgetList<Opacity>(
          find.ancestor(of: find.text(title), matching: find.byType(Opacity)),
        )
        .fold(1, (all, layer) => all * layer.opacity);
    expect(opacityOf('Everyone'), 1);
    expect(opacityOf('Only your team'), CatchOpacity.disabledControl);
  });
}
