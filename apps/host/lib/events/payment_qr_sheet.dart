import 'package:catch_host_app/events/payment_qr_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/device/qr_camera_viewport.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reads the organizer's own payment QR for [rail] and returns the text
/// inside it. Null when the host closes the sheet.
Future<String?> showHostPaymentQrSheet(
  BuildContext context,
  CatalogTransferRail rail,
) => showCatchBottomSheet<String>(
  context: context,
  builder: (_) => HostPaymentQrSheet(rail: rail),
);

/// The camera, and a picture from the phone where pictures can be read. A
/// code that is not a payment QR for [rail] is refused in place, so the host
/// can try another.
class HostPaymentQrSheet extends ConsumerStatefulWidget {
  const HostPaymentQrSheet({
    super.key,
    required this.rail,
    this.cameraOn = true,
  });

  final CatalogTransferRail rail;

  /// Whether the camera runs: off in previews, where there is none.
  final bool cameraOn;

  @override
  ConsumerState<HostPaymentQrSheet> createState() => _HostPaymentQrSheetState();
}

enum _QrProblem { noCode, wrongCode, unreadable }

class _HostPaymentQrSheetState extends ConsumerState<HostPaymentQrSheet> {
  _QrProblem? _problem;
  bool _reading = false;
  bool _done = false;

  void _accept(String text) {
    if (_done) return;
    if (!isTransferPayee(widget.rail, text)) {
      if (_problem != _QrProblem.wrongCode) {
        setState(() => _problem = _QrProblem.wrongCode);
      }
      return;
    }
    // The camera reports the same code every frame; one is enough.
    _done = true;
    Navigator.of(context).pop(text);
  }

  Future<void> _choosePicture(
    Future<PaymentQrPicture> Function() choose,
  ) async {
    setState(() {
      _reading = true;
      _problem = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_HostPaymentQrSheetState._choosePicture:await:choose watch CAT156 -- The picker is paymentQrPictureProvider's own function, chosen by build; the sheet only holds the local reading flag and shows why a picture was refused.
      final (:chosen, :text) = await choose();
      if (!mounted) return;
      if (text != null) {
        _accept(text);
      } else if (chosen) {
        setState(() => _problem = _QrProblem.noCode);
      }
    } on Object {
      if (mounted) setState(() => _problem = _QrProblem.unreadable);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final choosePicture = ref.watch(paymentQrPictureProvider);
    final problem = switch (_problem) {
      null => null,
      _QrProblem.noCode => l10n.hostPaymentQrNotFound,
      _QrProblem.wrongCode => l10n.hostPaymentQrWrong,
      _QrProblem.unreadable => l10n.hostPaymentQrUnreadable,
    };
    return CatchSheet.standard(
      key: const ValueKey<String>('payment-qr-sheet'),
      title: l10n.hostPaymentQrTitle,
      subtitle: choosePicture == null
          ? l10n.hostPaymentQrCameraBody
          : l10n.hostPaymentQrSheetBody,
      footer: choosePicture == null
          ? null
          : CatchButton.sheet(
              key: const ValueKey<String>('payment-qr-choose'),
              role: CatchButtonEmphasis.commit,
              label: l10n.hostPaymentQrChoose,
              status: _reading
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: () => _choosePicture(choosePicture),
            ),
      child: CatchStack(
        children: [
          CatchSurface(
            padding: CatchSurfacePadding.none,
            aspect: 1,
            child: QrCameraViewport(
              active: widget.cameraOn && !_reading,
              onCode: _accept,
            ),
          ),
          if (problem != null)
            CatchNotice.inline(
              key: const ValueKey<String>('payment-qr-problem'),
              tone: CatchNoticeTone.warning,
              body: problem,
            ),
        ],
      ),
    );
  }
}
