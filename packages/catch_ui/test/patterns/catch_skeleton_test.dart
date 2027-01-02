import 'dart:ui' as ui;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frameKey = ValueKey('loading-frame');
const _actionKey = ValueKey('loading-action');

void main() {
  testWidgets('a keyboard cannot get into a field that is still loading', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget page({required bool loading}) => MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: CatchSkeleton.content(
          enabled: loading,
          child: TextField(focusNode: focus),
        ),
      ),
    );
    await tester.pumpWidget(page(loading: true));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isFalse);

    await tester.pumpWidget(page(loading: false));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
  });

  for (final brightness in Brightness.values) {
    for (final manual in [true, false]) {
      for (final reduceMotion in [false, true]) {
        testWidgets(
          '${brightness.name} ${manual ? 'explicit' : 'derived'} loading '
          '${reduceMotion ? 'stays static' : 'animates'}',
          (tester) async {
            await _mount(
              tester,
              child: manual
                  ? CatchSkeleton.box(width: 120, height: 32)
                  : const CatchSkeleton.content(child: Text('Loading details')),
              brightness: brightness,
              reduceMotion: reduceMotion,
            );
            // Observe two known phases of the token-owned animation cycle.
            // Waiting for settlement cannot prove a repeating effect moves.
            await tester.pump(CatchMotion.skeletonShimmer ~/ 4);
            final first = await _pixels(tester);
            await tester.pump(CatchMotion.skeletonShimmer ~/ 4);
            final second = await _pixels(tester);
            expect(listEquals(first, second), reduceMotion);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name} loading keeps the boxes of the page, with '
        'its shapes on them', (tester) async {
      await _mount(
        tester,
        brightness: brightness,
        reduceMotion: true,
        child: const CatchSkeleton.content(
          child: CatchSurface(
            block: CatchSurfaceBlock.spotlight,
            color: CatchSurfaceColor.games,
            child: CatchText('Loading'),
          ),
        ),
      );
      final context = tester.element(find.byType(CatchSkeleton));
      final tile = CatchTokens.of(context).tile;
      final box = tester.getRect(find.byType(CatchSurface));
      // A colored card waits in the grey every box has.
      expect(
        await _colorAt(tester, box.bottomCenter - const Offset(0, 4)),
        tile,
      );
      expect(
        await _colorAt(
          tester,
          tester.getTopLeft(find.byType(CatchText)) + const Offset(12, 9),
        ),
        isNot(tile),
      );
    });
  }

  for (final name in ['', 'Asha Rao']) {
    testWidgets(
      'a picture ${name.isEmpty ? 'without' : 'with'} a name loads as '
      'a full circle',
      (tester) async {
        await _mount(
          tester,
          reduceMotion: true,
          child: CatchSkeleton.content(
            child: CatchSurface(
              child: CatchAvatar.system(size: CatchAvatarSize.md, name: name),
            ),
          ),
        );
        final context = tester.element(find.byType(CatchSkeleton));
        final tile = CatchTokens.of(context).tile;
        final picture = tester.getRect(find.byType(CatchAvatar));
        // Grey to its edge on every side, and round: its corners stay clear.
        for (final edge in [
          picture.topCenter + const Offset(0, 3),
          picture.bottomCenter - const Offset(0, 3),
          picture.centerLeft + const Offset(3, 0),
          picture.centerRight - const Offset(3, 0),
        ]) {
          expect(await _colorAt(tester, edge), isNot(tile));
        }
        expect(
          await _colorAt(tester, picture.topLeft + const Offset(1, 1)),
          tile,
        );
      },
    );
  }

  testWidgets('loading hides placeholder labels and blocks their actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var presses = 0;
    try {
      await _mount(
        tester,
        child: CatchSkeleton.content(
          child: TextButton(
            key: _actionKey,
            onPressed: () => presses++,
            child: const Text('Real action'),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Real action'), findsNothing);
      await tester.tapAt(tester.getCenter(find.byKey(_actionKey)));
      await tester.pump();
      expect(presses, 0);

      await _mount(
        tester,
        child: CatchSkeleton.content(
          enabled: false,
          child: TextButton(
            key: _actionKey,
            onPressed: () => presses++,
            child: const Text('Real action'),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Real action'), findsOneWidget);
      await tester.tap(find.byKey(_actionKey));
      await tester.pump();
      expect(presses, 1);
    } finally {
      semantics.dispose();
    }
  });
}

Future<void> _mount(
  WidgetTester tester, {
  required Widget child,
  Brightness brightness = Brightness.light,
  bool reduceMotion = false,
}) => tester.pumpWidget(
  MaterialApp(
    key: UniqueKey(),
    theme: brightness == Brightness.light ? CatchTheme.light : CatchTheme.dark,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: _frameKey,
            child: SizedBox(
              width: 160,
              height: 80,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_frameKey),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return Uint8List.fromList(data.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  }))!;
}

Future<Color> _colorAt(WidgetTester tester, Offset global) async {
  final frame = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_frameKey),
  );
  final at = frame.globalToLocal(global);
  final width = frame.size.width.ceil();
  final pixels = await _pixels(tester);
  final start = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    pixels[start + 3],
    pixels[start],
    pixels[start + 1],
    pixels[start + 2],
  );
}
