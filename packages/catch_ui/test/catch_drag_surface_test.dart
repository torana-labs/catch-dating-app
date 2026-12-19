import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _row = ValueKey('row');

Widget _board({required bool enabled, required List<String> dropped}) =>
    MaterialApp(
      theme: CatchTheme.light,
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CatchDragSurface<String>(
                data: 'guest-a',
                enabled: enabled,
                child: const ColoredBox(
                  key: _row,
                  color: CatchTokens.editorialBlack,
                  child: SizedBox(height: 40),
                ),
              ),
              DragTarget<String>(
                onAcceptWithDetails: (details) => dropped.add(details.data),
                builder: (context, candidates, rejected) =>
                    const SizedBox(height: 120),
              ),
            ],
          ),
        ),
      ),
    );

final _feedback = find.byWidgetPredicate(
  (widget) => widget is Material && widget.type == MaterialType.transparency,
);

void main() {
  testWidgets('a disabled surface shows its child and cannot be dragged', (
    tester,
  ) async {
    final dropped = <String>[];
    await tester.pumpWidget(_board(enabled: false, dropped: dropped));

    expect(find.byKey(_row), findsOneWidget);
    expect(find.byType(Draggable<String>), findsNothing);
  });

  testWidgets(
    'a drag carries a same-width copy, dims the original and drops its data',
    (tester) async {
      final dropped = <String>[];
      await tester.pumpWidget(_board(enabled: true, dropped: dropped));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_row)),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump();

      expect(find.byKey(_row), findsNWidgets(2));
      expect(tester.getSize(_feedback), const Size(240, 40));
      final dimmed = tester.widget<Opacity>(
        find.ancestor(of: find.byKey(_row), matching: find.byType(Opacity)),
      );
      expect(dimmed.opacity, CatchOpacity.disabledControl);

      await gesture.moveBy(const Offset(0, 50));
      await gesture.up();
      await tester.pump();

      expect(dropped, ['guest-a']);
      expect(find.byKey(_row), findsOneWidget);
    },
  );
}
