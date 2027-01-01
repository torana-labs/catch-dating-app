import 'dart:async';

import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Opens one payment: what the guest paid, what was refunded, the provider's
/// fee and what reached the organizer, with the provider's payment id to
/// find it in the organizer's own dashboard.
Future<void> openHostSale(
  BuildContext context, {
  required HostSale sale,
  required String currencyCode,
}) => Navigator.of(context).push<void>(
  // page-route: in-place -- takes the payment the list already read; no read
  // fetches one payment alone.
  MaterialPageRoute<void>(
    builder: (_) => HostSaleScreen(sale: sale, currencyCode: currencyCode),
  ),
);

class HostSaleScreen extends StatelessWidget {
  const HostSaleScreen({
    super.key,
    required this.sale,
    required this.currencyCode,
  });

  final HostSale sale;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String money(int minor) => hostSalesMoney(locale, currencyCode, minor);
    String less(int minor) =>
        minor == 0 ? money(0) : l10n.hostSalesMinus(amount: money(minor));
    final paymentId = sale.providerPaymentId;
    return CatchRoot(
      child: CatchScreen(
        key: ValueKey<String>('host-sale-screen-${sale.paymentId}'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          kicker: l10n.hostSalesRowDetail(
            item: hostSaleItemName(l10n, sale),
            tickets: sale.placeCount,
          ),
          title: sale.guestName ?? l10n.hostSalesGuest,
          status: hostSaleBadge(l10n, sale.status)?.label,
        ),
        body: CatchPageBody.sections([
          CatchMetricSection(
            children: [
              CatchMetricTile.stat(
                label: l10n.hostSaleNet,
                value: money(sale.netMinor),
              ),
            ],
          ),
          CatchSection(
            key: const ValueKey<String>('host-sale-money'),
            children: [
              CatchFactRow(
                label: l10n.hostSalePaid,
                value: money(sale.amountMinor),
              ),
              if (sale.refundedMinor > 0)
                CatchFactRow(
                  label: l10n.hostSaleRefunded,
                  value: less(sale.refundedMinor),
                ),
              CatchFactRow(
                label: l10n.hostSaleFee,
                value: less(sale.providerFeeMinor),
              ),
              CatchFactRow(
                label: l10n.hostSalePaidAt,
                value: AppTimeFormatters.dateTime(sale.capturedAt),
              ),
              if (paymentId != null)
                CatchFactRow(
                  key: const ValueKey<String>('host-sale-payment-id'),
                  label: l10n.hostSalePaymentId,
                  value: paymentId,
                  action: CatchRowEndAction(
                    key: const ValueKey<String>('host-sale-copy-id'),
                    label: l10n.hostSaleCopy,
                    semanticLabel: l10n.hostSaleCopyPaymentId,
                    onPressed: () => unawaited(_copy(context, paymentId)),
                  ),
                ),
            ],
          ),
        ]),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String paymentId) async {
    await Clipboard.setData(ClipboardData(text: paymentId));
    if (!context.mounted) return;
    showCatchNotice(context, context.l10n.hostSalePaymentIdCopied);
  }
}
