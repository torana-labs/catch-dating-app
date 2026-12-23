import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(body: CatchRoot(child: child)),
  ),
);

BoxDecoration _bubble(WidgetTester tester, String text) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.text(text),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

void main() {
  testWidgets('a message the sender wrote is solid, one that went out on its '
      'own is an outline with its label above', (tester) async {
    await _pump(
      tester,
      const Column(
        children: [
          CatchChatBubble(
            text: 'Doors open at 7:30.',
            variant: CatchChatBubbleVariant.mine,
          ),
          CatchChatBubble(
            text: 'See you tomorrow.',
            variant: CatchChatBubbleVariant.mine,
            outlined: true,
            label: 'Automatic · Day-before reminder',
          ),
        ],
      ),
    );
    final t = CatchTokens.of(tester.element(find.text('See you tomorrow.')));
    final solid = _bubble(tester, 'Doors open at 7:30.');
    expect(solid.color, t.primary);
    expect(solid.border, isNull);
    final outlined = _bubble(tester, 'See you tomorrow.');
    expect(outlined.color, isNull);
    expect((outlined.border! as Border).top.color, t.line2);
    // Same corners: only the fill tells them apart.
    expect(outlined.borderRadius, solid.borderRadius);
    expect(
      tester.getBottomLeft(find.text('Automatic · Day-before reminder')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('See you tomorrow.')).dy),
    );
  });
}
