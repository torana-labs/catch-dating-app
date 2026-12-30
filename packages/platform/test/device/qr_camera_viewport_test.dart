import 'package:catch_platform/device/qr_camera_viewport.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  test('each QR value in a frame is handed on in order; empty codes are '
      'skipped', () {
    final codes = <String>[];
    dispatchQrCodes(['first', null, 'second'], codes.add);
    expect(codes, ['first', 'second']);
  });

  test('a frame with no readable code hands on nothing', () {
    final codes = <String>[];
    dispatchQrCodes(const [null, null], codes.add);
    expect(codes, isEmpty);
  });

  testWidgets('an inactive camera holds the frame with a quiet surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: QrCameraViewport(active: false, onCode: (_) {}),
        ),
      ),
    );

    expect(find.byType(MobileScanner), findsNothing);
    expect(
      find.descendant(
        of: find.byType(QrCameraViewport),
        matching: find.byType(CatchSurface),
      ),
      findsOneWidget,
    );
    expect(find.byType(CatchIcon), findsOneWidget);
  });

  for (final active in [true, false]) {
    testWidgets('with the camera ${active ? 'on' : 'off'} it fills a square '
        'surface, and the room it is given', (tester) async {
      final viewport = QrCameraViewport(active: active, onCode: (_) {});
      Future<Size> sizeIn(Widget child) async {
        await tester.pumpWidget(
          MaterialApp(
            home: CatchRoot(
              theme: CatchThemeMode.day,
              child: Center(child: child),
            ),
          ),
        );
        return tester.getSize(
          active
              ? find.byType(MobileScanner)
              : find.descendant(
                  of: find.byType(QrCameraViewport),
                  matching: find.byType(CatchSurface),
                ),
        );
      }

      final square = await sizeIn(
        SizedBox(
          width: 300,
          child: CatchSurface(
            padding: CatchSurfacePadding.none,
            aspect: 1,
            child: viewport,
          ),
        ),
      );
      expect(square.height, square.width);
      expect(square.width, greaterThan(290));
      if (!active) {
        // The tile around it is the frame, not a white block inside it.
        expect(
          tester
              .widget<CatchSurface>(
                find.descendant(
                  of: find.byType(QrCameraViewport),
                  matching: find.byType(CatchSurface),
                ),
              )
              .block,
          CatchSurfaceBlock.plain,
        );
      }
      expect(
        await sizeIn(SizedBox(width: 200, height: 360, child: viewport)),
        const Size(200, 360),
      );
    });
  }
}
