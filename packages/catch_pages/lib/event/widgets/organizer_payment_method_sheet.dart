import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_payment_method.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Catch's own payment page for an organizer-routed booking. It shows the
/// server-quoted amount and refund deadline, then returns the method the guest
/// picks; the provider's secure checkout opens on that method alone.
class OrganizerPaymentMethodSheet extends StatelessWidget {
  const OrganizerPaymentMethodSheet({
    super.key,
    required this.amountPaise,
    required this.currency,
    required this.providerLabel,
    this.refundDeadline,
  });

  final int amountPaise;
  final String currency;

  /// The brand name of the provider whose checkout takes the payment.
  final String providerLabel;
  final DateTime? refundDeadline;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final deadline = refundDeadline;
    return CatchSheet.standard(
      title: l10n.paymentMethodSheetTitle(
        amount: formatMinorCurrency(amountPaise, currencyCode: currency),
      ),
      subtitle: deadline == null
          ? l10n.paymentMethodSheetSeller
          // copy:allow-inline(Joins two governed payment-page sentences)
          : '${l10n.paymentMethodSheetSeller} '
                '${l10n.paymentMethodSheetRefundBy(deadline: AppTimeFormatters.dateTime(deadline))}',
      footer: CatchText(
        l10n.paymentMethodSheetSecureNote(provider: providerLabel),
        variant: CatchTextVariant.bodyMeta,
        tone: CatchTextTone.secondary,
      ),
      child: CatchSectionList(
        emptyStateOmitted: true,
        children: [
          CatchSection(
            kicker: l10n.paymentMethodSheetUpiHeading,
            children: [
              for (final (value, title) in [
                (OrganizerPaymentMethod.googlePay, l10n.paymentMethodGooglePay),
                (OrganizerPaymentMethod.phonePe, l10n.paymentMethodPhonePe),
                (OrganizerPaymentMethod.paytm, l10n.paymentMethodPaytm),
                (OrganizerPaymentMethod.otherUpi, l10n.paymentMethodOtherUpi),
              ])
                CatchIndexRow(
                  title: title,
                  titleMaxLines: 2,
                  end: const CatchRowEnd.opens(),
                  onTap: () => Navigator.of(context).pop(value),
                ),
            ],
          ),
          CatchSection(
            kicker: l10n.paymentMethodSheetOtherHeading,
            children: [
              for (final (value, title) in [
                (OrganizerPaymentMethod.card, l10n.paymentMethodCard),
                (
                  OrganizerPaymentMethod.netbanking,
                  l10n.paymentMethodNetbanking,
                ),
              ])
                CatchIndexRow(
                  title: title,
                  titleMaxLines: 2,
                  end: const CatchRowEnd.opens(),
                  onTap: () => Navigator.of(context).pop(value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
