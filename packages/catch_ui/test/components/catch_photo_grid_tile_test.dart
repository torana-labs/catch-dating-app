import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _photo = 'assets/branding/catch_icon.png';

Future<void> _pump(WidgetTester tester, CatchPhotoGridTile tile) =>
    tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Center(child: SizedBox(width: 168, height: 224, child: tile)),
      ),
    );

bool _dashed(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .any((paint) => paint.foregroundPainter is CatchDashedOutlinePainter);

/// The widths of every solid edge that shows in the tile.
Iterable<double> _edges(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(find.byType(DecoratedBox))
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .map((decoration) => decoration.border)
    .whereType<Border>()
    .where((border) => border.top.color.a > 0)
    .map((border) => border.top.width);

void main() {
  testWidgets('an empty tile is a dashed button that adds a photo', (
    tester,
  ) async {
    var pressed = 0;
    await _pump(
      tester,
      CatchPhotoGridTile(label: 'Add photo 2', onPress: () => pressed++),
    );

    expect(_dashed(tester), isTrue);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Add photo 2')),
      isSemantics(
        label: 'Add photo 2',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
      ),
    );
    await tester.tap(find.byType(CatchPhotoGridTile));
    expect(pressed, 1);
  });

  testWidgets('an uploading tile shows its stripes label and takes no press', (
    tester,
  ) async {
    var pressed = 0;
    await _pump(
      tester,
      CatchPhotoGridTile(
        label: 'Photo 3 uploading',
        loading: true,
        placeholderLabel: 'PHOTO 03',
        onPress: () => pressed++,
        onDelete: () {},
      ),
    );

    expect(find.text('PHOTO 03'), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    expect(find.byType(CatchIconAction), findsNothing);
    // A loading tile ignores the press, so press where it is drawn.
    await tester.tapAt(tester.getCenter(find.byType(CatchPhotoGridTile)));
    expect(pressed, 0);
  });

  testWidgets('a photo tile shows its badge and two round marks of one size', (
    tester,
  ) async {
    var deleted = 0;
    const deleteKey = ValueKey('delete');
    await _pump(
      tester,
      CatchPhotoGridTile(
        label: 'Edit photo 1',
        photoUrl: _photo,
        onPress: () {},
        badge: ' MAIN ',
        onDelete: () => deleted++,
        deleteLabel: 'Delete photo 1',
        deleteKey: deleteKey,
      ),
    );

    expect(_dashed(tester), isFalse);
    expect(_edges(tester), isEmpty, reason: 'a photo has no outline');
    expect(find.text('MAIN'), findsOneWidget);

    final tile = tester.getRect(find.byType(CatchPhotoGridTile));
    final edit = tester.getRect(
      find.descendant(
        of: find.byType(CatchIconTile),
        matching: find.byType(DecoratedBox),
      ),
    );
    final delete = tester.getRect(
      find.descendant(
        of: find.byKey(deleteKey),
        matching: find.byType(CatchPaintSurface),
      ),
    );
    expect(edit.size, const Size.square(CatchLayout.photoSlotMarkExtent));
    expect(delete.size, edit.size);
    expect(delete.center.dx, edit.center.dx);
    expect(delete.top - tile.top, tile.bottom - edit.bottom);
    expect(
      tester.widget<CatchIconAction>(find.byKey(deleteKey)).borderRadius,
      tester.widget<CatchIconTile>(find.byType(CatchIconTile)).radius,
    );
    await tester.tap(find.byKey(deleteKey));
    expect(deleted, 1);
  });

  testWidgets('a reorder target draws the selected edge', (tester) async {
    await _pump(
      tester,
      CatchPhotoGridTile(
        label: 'Edit photo 2',
        photoUrl: _photo,
        onPress: () {},
        reorderTarget: true,
      ),
    );

    expect(_edges(tester), [CatchStroke.selected]);
  });
}
