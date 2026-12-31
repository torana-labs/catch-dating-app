import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// What a guest scans or types to pay [payee]: a QR for the amount where the
/// method has one, and the address itself. It shows how to pay and never
/// that anyone paid, so staff still check the guest's app.
class DoorPaymentPayeeSection extends StatelessWidget {
  const DoorPaymentPayeeSection({
    super.key,
    required this.payee,
    required this.currency,
    required this.amountMinor,
  });

  final DoorPayee payee;
  final String currency;

  /// The amount as typed so far; null while it is not one.
  final int? amountMinor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final amount = amountMinor;
    final data = amount == null
        ? null
        : transferQrPayload(
            payee.rail,
            payee: payee.payee,
            payeeName: payee.payeeName,
            amountMinor: amount,
            currency: currency,
            note: payee.note,
          );
    return CatchStack(
      key: const ValueKey<String>('door-payment-payee'),
      align: CatchStackAlign.center,
      gap: CatchStackGap.g8,
      children: [
        if (data != null)
          CatchSurface(
            block: CatchSurfaceBlock.floating,
            padding: CatchSurfacePadding.sm,
            child: QrImageView(
              key: const ValueKey<String>('door-payment-qr'),
              data: data,
              semanticsLabel: l10n.doorPaymentQrLabel,
              size: CatchLayout.eventSuccessVenueQrExtent,
              padding: EdgeInsets.zero,
              backgroundColor: CatchTokens.editorialWhite,
            ),
          ),
        CatchText(
          payee.rail.payeeIsQr
              ? l10n.doorPaymentPayTo(
                  method: payee.rail.label,
                  payee: transferQrOwner(payee.payee) ?? payee.payeeName,
                )
              : l10n.doorPaymentPayTo(
                  method: payee.rail.payeeLabel ?? payee.rail.label,
                  payee: payee.payee,
                ),
          align: TextAlign.center,
        ),
        CatchText(
          l10n.doorPaymentPayeeNote,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
          align: TextAlign.center,
        ),
      ],
    );
  }
}
