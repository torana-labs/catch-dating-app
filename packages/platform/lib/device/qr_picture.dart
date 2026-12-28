import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'qr_picture.g.dart';

/// Reads the text of the QR code in the picture at a path; null when the
/// picture holds none.
typedef QrPictureReader = Future<String?> Function(String path);

/// Reads QR codes from saved pictures, or null in a browser, where the
/// scanner reads only the camera.
@riverpod
QrPictureReader? qrPictureReader(Ref ref) => kIsWeb ? null : readQrPicture;

Future<String?> readQrPicture(String path) async {
  final controller = MobileScannerController(autoStart: false);
  try {
    final capture = await controller.analyzeImage(
      path,
      formats: const [BarcodeFormat.qrCode],
    );
    return firstQrText(capture?.barcodes.map((code) => code.rawValue));
  } finally {
    await controller.dispose();
  }
}

/// The first code with text, as a picture can hold several.
@visibleForTesting
String? firstQrText(Iterable<String?>? values) =>
    values?.nonNulls.where((text) => text.isNotEmpty).firstOrNull;
