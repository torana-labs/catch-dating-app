import 'dart:async';

import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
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
    final fieldCopy = catchFieldCopy(l10n);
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
        body: CatchPageBody.screen(
          children: [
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
                CatchField.read(
                  copy: fieldCopy,
                  title: l10n.hostSalePaid,
                  valueText: money(sale.amountMinor),
                ),
                if (sale.refundedMinor > 0)
                  CatchField.read(
                    copy: fieldCopy,
                    title: l10n.hostSaleRefunded,
                    valueText: less(sale.refundedMinor),
                  ),
                CatchField.read(
                  copy: fieldCopy,
                  title: l10n.hostSaleFee,
                  valueText: less(sale.providerFeeMinor),
                ),
                CatchField.read(
                  copy: fieldCopy,
                  title: l10n.hostSalePaidAt,
                  valueText: DateFormat.yMMMd(
                    locale,
                  ).add_jm().format(sale.capturedAt),
                  valueMaxLines: 2,
                ),
                if (paymentId != null)
                  CatchIndexRow(
                    key: const ValueKey<String>('host-sale-payment-id'),
                    title: l10n.hostSalePaymentId,
                    subtitle: paymentId,
                    end: CatchRowEnd.action(
                      key: const ValueKey<String>('host-sale-copy-id'),
                      label: l10n.hostSaleCopy,
                      semanticLabel: l10n.hostSaleCopyPaymentId,
                      onPressed: () => unawaited(_copy(context, paymentId)),
                    ),
                    onTap: null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String paymentId) async {
    await Clipboard.setData(ClipboardData(text: paymentId));
    if (!context.mounted) return;
    showCatchNotice(context, context.l10n.hostSalePaymentIdCopied);
  }
}
