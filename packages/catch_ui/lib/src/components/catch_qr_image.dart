import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// How wide the white square is: md in a ticket, lg where someone holds a
/// phone up to the screen.
enum CatchQrImageSize {
  md(CatchLayout.guestTicketQrExtent, CatchSpacing.s2),
  lg(CatchLayout.eventSuccessVenueQrExtent + CatchSpacing.s8, CatchSpacing.s4);

  const CatchQrImageSize(this.extent, this.quietZone);

  final double extent;

  /// The empty edge a camera needs around the code.
  final double quietZone;
}

/// A code to scan: [value] in ink on a white square with 16 corners.
///
/// It is white on every ground, at night too, because some scanners misread an
/// inverted code. It keeps its own quiet zone, so it needs no box around it.
/// [spent] fades a code that no longer works.
class CatchQrImage extends StatelessWidget {
  const CatchQrImage({
    super.key,
    required this.value,
    required this.semanticLabel,
    this.size = CatchQrImageSize.lg,
    this.spent = false,
  });

  /// What a scanner reads, usually a link.
  final String value;

  /// What the code is for: "Payment QR code".
  final String semanticLabel;
  final CatchQrImageSize size;
  final bool spent;

  @override
  Widget build(BuildContext context) {
    final ink = CatchTokens.light.ink;
    return Opacity(
      opacity: spent ? CatchOpacity.guestTicketSpentCode : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CatchTokens.editorialWhite,
          borderRadius: BorderRadius.circular(CatchRadius.md),
        ),
        child: QrImageView(
          data: value,
          semanticsLabel: semanticLabel,
          size: size.extent,
          padding: EdgeInsets.all(size.quietZone),
          eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: ink),
          dataModuleStyle: QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: ink,
          ),
        ),
      ),
    );
  }
}
