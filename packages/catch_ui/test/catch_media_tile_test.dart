import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _tile = ValueKey('tile');

Widget _host(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 160, height: 200, child: child),
    ),
  ),
);

void main() {
  testWidgets('the tile fills with the tile color and clips its children to '
      'its medium corners', (tester) async {
    await tester.pumpWidget(
      _host(const CatchMediaTile(key: _tile, children: [Text('photo')])),
    );

    final clip = tester.widget<ClipRRect>(
      find.descendant(of: find.byKey(_tile), matching: find.byType(ClipRRect)),
    );
    expect(
      clip.borderRadius,
      const BorderRadius.all(Radius.circular(CatchRadius.md)),
    );
    final t = CatchTokens.of(tester.element(find.byKey(_tile)));
    expect(
      tester
          .widgetList<ColoredBox>(
            find.descendant(
              of: find.byKey(_tile),
              matching: find.byType(ColoredBox),
            ),
          )
          .first
          .color,
      t.tile,
    );
    expect(tester.getSize(find.text('photo')), const Size(160, 200));
  });

  testWidgets('a pressable tile presses as a whole, over its children', (
    tester,
  ) async {
    var presses = 0;
    await tester.pumpWidget(
      _host(
        CatchMediaTile(
          key: _tile,
          onPress: () => presses++,
          children: const [Center(child: Text('Add photos'))],
        ),
      ),
    );

    await tester.tapAt(
      tester.getTopLeft(find.byKey(_tile)) + const Offset(8, 8),
    );
    expect(presses, 1);
  });

  testWidgets('the banner sits on an ink scrim, a danger scrim once failed, '
      'and shows a spinner while busy', (tester) async {
    await tester.pumpWidget(
      _host(const CatchMediaStatusBanner(label: 'Uploading 40%', busy: true)),
    );
    final t = CatchTokens.of(tester.element(find.text('Uploading 40%')));
    Color scrim() => tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .firstWhere((box) => box.color.a < 1 && box.color.a > 0)
        .color;
    expect(scrim(), t.ink.withValues(alpha: CatchOpacity.hostMediaStatusScrim));
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);

    await tester.pumpWidget(
      _host(const CatchMediaStatusBanner(label: 'Upload failed', failed: true)),
    );
    expect(
      scrim(),
      t.danger.withValues(alpha: CatchOpacity.hostMediaStatusScrim),
    );
    expect(find.byType(CatchLoadingIndicator), findsNothing);
  });

  testWidgets('a failed banner with onPress is the retry button', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      _host(
        CatchMediaStatusBanner(
          label: 'Upload failed · Retry',
          failed: true,
          onPress: () => retries++,
        ),
      ),
    );

    // The press layer lies over the label, so tap the banner's place.
    await tester.tapAt(tester.getCenter(find.byType(CatchMediaStatusBanner)));
    expect(retries, 1);
  });
}
