import 'dart:convert';
import 'dart:typed_data';

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A 1x1 transparent PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Widget _frame(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Center(child: SizedBox(width: 200, height: 250, child: child)),
);

void main() {
  testWidgets('a memory picture reports once that it drew', (tester) async {
    final results = <bool>[];
    final image = MemoryImage(_png);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _frame(
          CatchNetworkImage.memory(
            image,
            semanticLabel: 'Preview',
            onResolved: results.add,
          ),
        ),
      );
      await precacheImage(image, tester.element(find.byType(Image)));
    });
    await tester.pump();

    expect(results, isNotEmpty);
    expect(results.toSet(), {true});
    expect(find.bySemanticsLabel('Preview'), findsOneWidget);
    await image.evict();
  });

  testWidgets('a memory picture that fails shows the fallback', (tester) async {
    final results = <bool>[];
    final image = MemoryImage(Uint8List.fromList([1, 2, 3, 4]));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _frame(CatchNetworkImage.memory(image, onResolved: results.add)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(results, contains(false));
    expect(results, isNot(contains(true)));
    expect(find.byType(CatchImageFallbackSurface), findsOneWidget);
    await image.evict();
  });

  testWidgets('a zoomable picture is captured inside its rounded corner', (
    tester,
  ) async {
    final capture = GlobalKey();
    await tester.pumpWidget(
      _frame(
        CatchNetworkImage.memory(
          MemoryImage(_png),
          corner: CatchNetworkImageSize.lg,
          maxZoom: 4,
          captureKey: capture,
        ),
      ),
    );

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.maxScale, 4);
    expect(viewer.minScale, 1);
    final boundary = find.byKey(capture);
    expect(boundary, findsOneWidget);
    expect(
      find.ancestor(of: boundary, matching: find.byType(ClipRRect)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: boundary, matching: find.byType(InteractiveViewer)),
      findsOneWidget,
    );
  });
}
