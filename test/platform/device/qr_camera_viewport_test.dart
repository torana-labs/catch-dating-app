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
}
