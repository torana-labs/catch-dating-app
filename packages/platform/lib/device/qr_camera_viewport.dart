import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// A live camera view that reads QR codes, for check-in and door scanning.
///
/// It hands [onCode] the raw text of every QR code in each frame, in the
/// order the camera reports them, and skips codes with no text. Telling a
/// good code from a bad one, and ignoring a code held in front of the camera
/// for several frames, is the caller's job.
///
/// While [active] is false the camera is off and a quiet surface with the
/// scan mark holds the frame: before permission is asked, behind a result
/// sheet, and in Widgetbook and tests, where no camera exists.
///
/// Both fill the room they are given. A column or a [CatchSurface] with an
/// aspect gives any height, which the camera cannot lay out in, so there both
/// are a square.
class QrCameraViewport extends StatefulWidget {
  const QrCameraViewport({super.key, required this.onCode, this.active = true});

  /// Called with the raw text of each QR code the camera reads.
  final ValueChanged<String> onCode;

  /// Whether the camera runs. Defaults to true.
  final bool active;

  @override
  State<QrCameraViewport> createState() => _QrCameraViewportState();
}

class _QrCameraViewportState extends State<QrCameraViewport> {
  MobileScannerController? _controller;

  MobileScannerController get _camera => _controller ??=
      MobileScannerController(formats: const [BarcodeFormat.qrCode]);

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.active
        ? MobileScanner(
            controller: _camera,
            onDetect: (capture) => dispatchQrCodes(
              capture.barcodes.map((barcode) => barcode.rawValue),
              widget.onCode,
            ),
          )
        : CatchSurface(
            // Already on a tile, the tile is the frame; another would turn it
            // white.
            block: CatchRootScope.groundOf(context) == CatchGround.tile
                ? CatchSurfaceBlock.plain
                : CatchSurfaceBlock.tile,
            padding: CatchSurfacePadding.md,
            child: Center(
              child: CatchIcon(CatchIcons.scanQr, size: CatchIconSize.lg),
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          ? SizedBox.expand(child: view)
          : AspectRatio(aspectRatio: 1, child: view),
    );
  }
}

/// Hands each non-null value to [onCode], in order. [QrCameraViewport] calls it
/// with the raw values of one camera frame.
@visibleForTesting
void dispatchQrCodes(Iterable<String?> values, ValueChanged<String> onCode) {
  for (final value in values) {
    if (value != null) onCode(value);
  }
}
