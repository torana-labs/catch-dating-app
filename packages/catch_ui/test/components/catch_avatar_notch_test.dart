import 'dart:ui' as ui;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _behind = Color(0xFF123456);
const _size = CatchAvatarSize.lg;

/// [_behind], give or take the smoothed edge of a thin gap.
final Matcher _isBehind = predicate<Color>(
  (color) =>
      (color.r - _behind.r).abs() < 0.06 &&
      (color.g - _behind.g).abs() < 0.06 &&
      (color.b - _behind.b).abs() < 0.06,
  'the colour behind',
);

void main() {
  /// The colour drawn at [spot], from the picture's top left.
  Future<Color> pixel(
    WidgetTester tester,
    CatchAvatar avatar,
    Offset spot, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    const boundary = ValueKey('boundary');
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Directionality(
          textDirection: direction,
          child: RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: _behind,
              child: Align(alignment: Alignment.topLeft, child: avatar),
            ),
          ),
        ),
      ),
    );
    final render = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundary),
    );
    final bytes = (await tester.runAsync(() async {
      final image = await render.toImage();
      return image.toByteData(format: ui.ImageByteFormat.rawRgba);
    }))!;
    final at =
        (spot.dy.floor() * render.size.width.toInt() + spot.dx.floor()) * 4;
    return Color.fromARGB(
      bytes.getUint8(at + 3),
      bytes.getUint8(at),
      bytes.getUint8(at + 1),
      bytes.getUint8(at + 2),
    );
  }

  testWidgets('what is behind an avatar shows around its status dot', (
    tester,
  ) async {
    final avatar = CatchAvatar.system(
      size: _size,
      name: 'Kabir Rao',
      status: CatchAvatarStatus.checkedIn,
    );
    final edge = _size.extent;
    // The dot's box is 9 wide in the corner: a gap of 1.5, then the dot. Its
    // left end lies over the picture.
    expect(
      await pixel(tester, avatar, Offset(edge - 8.5, edge - 4.5)),
      _behind,
    );
    expect(
      await pixel(tester, avatar, Offset(edge - 4.5, edge - 4.5)),
      isNot(_isBehind),
      reason: 'the dot',
    );
    expect(
      await pixel(tester, avatar, Offset(edge / 2, edge - 4.5)),
      isNot(_isBehind),
      reason: 'the picture',
    );
  });

  for (final direction in TextDirection.values) {
    testWidgets('and around its edit mark, ${direction.name}', (tester) async {
      var edits = 0;
      final avatar = CatchAvatar.system(
        size: _size,
        name: 'Tempo Social Club',
        variant: CatchAvatarVariant.square,
        editLabel: 'Change logo',
        onEdit: () => edits++,
      );
      final edge = _size.extent;
      // Past the corner by the overhang, then the mark's box, then its gap.
      final gap = edge + 4 - 24 + 0.5;
      final y = edge + 4 - 12;
      final x = direction == TextDirection.ltr ? gap : edge - gap;
      expect(
        await pixel(tester, avatar, Offset(x, y), direction: direction),
        _isBehind,
      );
      await tester.tap(find.byType(CatchAvatar));
      expect(edits, 1);
    });
  }
}
