import 'package:catch_host_app/organizer/refunds_section.dart';
import 'package:catch_host_app/organizer/sales_line_row.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Sales under its title card (`HostSalesTitleCard`) in board order: refunds
/// still to make, what the month's net is made of, the months before it, and
/// every payment in it. The organizer's own money only:
/// Catch's charges stay off the app (App Store guideline 3.1.3(f)).
class HostSalesBody extends StatelessWidget {
  const HostSalesBody({
    super.key,
    required this.state,
    required this.onAction,
    required this.onOpenSale,
    this.onConfirmRefund,
  });

  final HostSalesState state;
  final ValueChanged<HostSalesAction> onAction;
  final ValueChanged<HostSale> onOpenSale;

  /// Records a refund the owner already made in their own payment dashboard.
  final ValueChanged<OrganizerRefund>? onConfirmRefund;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final monthName = DateFormat.yMMMM(locale).format(state.month.firstDay);
    final summary = state.summary;
    // A part that failed is left out: the notice says why, and a placeholder
    // would look like it is still on its way.
    final failed = state.error != null;
    final page = state.page;
    String money(int minor) =>
        hostSalesMoney(locale, state.currencyCode, minor);

    // What the net is made of: sales, refunds and the provider's fees.
    final breakdown = summary == null && failed
        ? null
        : summary == null
        ? CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var index = 0; index < 3; index++)
                  HostSalesLineRow(
                    'loading-$index',
                    CatchSkeleton.sampleRecordTitle,
                    money(0),
                  ),
              ],
            ),
          )
        : _HostSalesBreakdown(summary: summary, currency: state.currencyCode);

    // Two currencies never add up: each has its own lines and its own net.
    final others = [
      for (final total in state.otherSales)
        if (total.currency case final currency?)
          _HostSalesBreakdown(
            summary: total,
            currency: currency,
            isOther: true,
          ),
    ];

    // Memberships renew on their own, so they stay out of the net above.
    final totals = state.memberships ?? const [];
    final memberships = totals.isEmpty
        ? null
        : CatchSection(
            key: const ValueKey<String>('host-sales-memberships'),
            title: l10n.hostSalesMembershipsTitle,
            children: [
              for (final total in totals) ...[
                HostSalesLineRow(
                  'members-${total.currency}',
                  l10n.hostSalesMembershipsPaid,
                  hostSalesMoney(locale, total.currency, total.paidMinor),
                  l10n.hostSalesMembershipsNote(payments: total.paymentCount),
                ),
                if (total.receivedMinor != total.paidMinor)
                  HostSalesLineRow(
                    'members-received-${total.currency}',
                    l10n.hostSalesMembershipsReceived,
                    hostSalesMoney(locale, total.currency, total.receivedMinor),
                  ),
              ],
            ],
          );

    // Six months of sales on one scale, the month on screen last.
    final short = DateFormat.MMM(locale);
    final months = state.month.trailing(state.history.length);
    final chart = CatchBarIndicator.chart(
      key: const ValueKey<String>('host-sales-chart'),
      label: l10n.hostSalesChartLabel,
      bars: [
        for (final (index, month) in months.indexed)
          CatchBarIndicatorBar(
            label: short.format(month.firstDay),
            value: currencyMajorUnits(
              state.history[index]?.amountMinor ?? 0,
              state.currencyCode,
            ).round(),
            valueLabel: hostSalesCompactMoney(
              locale,
              state.currencyCode,
              state.history[index]?.amountMinor ?? 0,
            ),
            partial: month == state.currentMonth,
          ),
      ],
    );
    final history = failed && state.history.any((item) => item == null)
        ? null
        : CatchSection(
            title: l10n.hostSalesChartTitle,
            note: l10n.hostSalesChartNote,
            children: [
              if (state.history.any((item) => item == null))
                CatchSkeleton.content(child: chart)
              else
                chart,
            ],
          );

    // The month's payments, newest first, with refunds on their own.
    final refunds = state.filter == HostSalesFilter.refunds;
    final payments = CatchStack(
      children: [
        CatchSection(
          title: l10n.hostSalesPaymentsTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchPageTabBar<HostSalesFilter>.segmented(
              key: const ValueKey<String>('host-sales-filter'),
              selected: state.filter,
              label: l10n.hostSalesFilterLabel,
              onChanged: (filter) => onAction(
                filter == HostSalesFilter.refunds
                    ? HostSalesAction.showRefunds
                    : HostSalesAction.showAll,
              ),
              options: [
                CatchOption(
                  value: HostSalesFilter.all,
                  label: l10n.hostSalesFilterAll,
                ),
                CatchOption(
                  value: HostSalesFilter.refunds,
                  label: l10n.hostSalesFilterRefunds,
                ),
              ],
            ),
          ],
        ),
        if (page == null && !failed)
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var index = 0; index < 3; index++)
                  CatchIndexRow(
                    title: CatchSkeleton.samplePersonName,
                    subtitle: CatchSkeleton.sampleSupportingText,
                    meta: CatchSkeleton.sampleContextText,
                    end: CatchRowEnd.value(money(0)),
                    onTap: null,
                  ),
              ],
            ),
          )
        else if (page != null && page.sales.isEmpty)
          CatchText(
            refunds
                ? l10n.hostSalesRefundsEmpty(month: monthName)
                : l10n.hostSalesEmpty(month: monthName),
            key: const ValueKey<String>('host-sales-empty'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          )
        else if (page != null)
          CatchSection(
            key: const ValueKey<String>('host-sales-payments'),
            children: [
              for (final sale in page.sales)
                HostSaleRow(
                  key: ValueKey<String>('host-sale-${sale.paymentId}'),
                  sale: sale,
                  onOpen: () => onOpenSale(sale),
                ),
            ],
          ),
        if (page?.hasMore ?? false)
          CatchButton(
            key: const ValueKey<String>('host-sales-more'),
            label: l10n.hostSalesShowMore,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => onAction(HostSalesAction.showMore),
          ),
      ],
    );

    final toMake = state.refunds ?? const <OrganizerRefund>[];
    return CatchPageBody.screen(
      children: [
        // Guests waiting for money come before what was earned. Refunds that
        // can't be read say so; while they load, or with none, nothing shows.
        if (state.refunds == null && state.refundsError != null)
          CatchNotice.inline(
            key: const ValueKey<String>('host-sales-refunds-unreadable'),
            body: l10n.hostOrganizerRefundsFailed,
            tone: CatchNoticeTone.warning,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.hostOrganizerRetry,
                onPressed: () => onAction(HostSalesAction.retryRefunds),
              ),
            ],
          )
        else if (toMake.isNotEmpty)
          OrganizerRefundsSection(
            refunds: toMake,
            now: state.now ?? state.currentMonth.firstDay,
            confirming: state.confirmingRefundId != null,
            failed: state.refundsError != null,
            ownerName: state.ownerName,
            onConfirm: state.isOwner
                ? (refund) => onConfirmRefund?.call(refund)
                : null,
          ),
        if (state.nothingYet)
          CatchNotice.inline(
            key: const ValueKey<String>('host-sales-nothing'),
            title: l10n.hostSalesNothingTitle,
            body: l10n.hostSalesNothingBody,
            tone: CatchNoticeTone.neutral,
          )
        else ...[
          if (failed)
            CatchNotice.inline(
              key: const ValueKey<String>('host-sales-failed'),
              title: l10n.hostSalesFailed,
              body: l10n.hostSalesFailedBody,
              tone: CatchNoticeTone.warning,
              actions: [
                CatchNoticeAction.reload(
                  label: l10n.hostOrganizerRetry,
                  onPressed: () => onAction(HostSalesAction.retry),
                ),
              ],
            ),
          ?breakdown,
          ...others,
          ?memberships,
          ?history,
          if (page != null || !failed) payments,
        ],
      ],
    );
  }
}

/// What a month's net in one currency is made of: sales, refunds and the
/// provider's fees. With [isOther] it is not the currency the page is in, so
/// it names itself and its own net.
class _HostSalesBreakdown extends StatelessWidget {
  const _HostSalesBreakdown({
    required this.summary,
    required this.currency,
    this.isOther = false,
  });

  final HostSalesSummary summary;
  final String currency;
  final bool isOther;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    // A market with one provider names it: every sale there runs through it.
    final provider = switch (providersForCurrency(currency)) {
      [final only] => only.label,
      _ => null,
    };
    String money(int minor) => hostSalesMoney(locale, currency, minor);
    String less(int minor) =>
        minor == 0 ? money(0) : l10n.hostSalesMinus(amount: money(minor));
    return CatchSection(
      key: ValueKey<String>(
        isOther ? 'host-sales-breakdown-$currency' : 'host-sales-breakdown',
      ),
      title: isOther ? currency : null,
      children: [
        HostSalesLineRow(
          'line-sales',
          l10n.hostSalesLineSales,
          money(summary.amountMinor),
          l10n.hostSalesLineSalesNote(
            payments: summary.paymentCount,
            tickets: summary.placeCount,
          ),
        ),
        HostSalesLineRow(
          'line-refunds',
          l10n.hostSalesLineRefunds,
          less(summary.refundedMinor),
        ),
        HostSalesLineRow(
          'line-fees',
          provider == null
              ? l10n.hostSalesLineFees
              : l10n.hostSalesLineProviderFees(provider: provider),
          less(summary.providerFeeMinor),
          currency == 'INR' ? l10n.hostSalesLineFeesNote : null,
        ),
        if (isOther)
          HostSalesLineRow(
            'line-net-$currency',
            l10n.hostSalesNetKicker,
            money(summary.netMinor),
          ),
      ],
    );
  }
}

/// One payment's row: who paid, what for, when and whether any of it was
/// refunded, with the amount at its end.
class HostSaleRow extends StatelessWidget {
  const HostSaleRow({super.key, required this.sale, required this.onOpen});

  final HostSale sale;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final name = sale.guestName ?? l10n.hostSalesGuest;
    final date = AppTimeFormatters.monthDayTime(sale.capturedAt);
    final refund = hostSaleBadge(l10n, sale);
    return CatchIndexRow(
      title: name,
      titleMaxLines: 2,
      subtitle: hostSaleDetail(l10n, sale),
      meta: refund == null
          ? date
          : l10n.hostSalesRowRefund(date: date, status: refund.label),
      end: CatchRowEnd.value(
        hostSalesMoney(locale, sale.currency, sale.amountMinor),
      ),
      onTap: onOpen,
    );
  }
}

/// The refund badge a sale carries, or null when none of it was refunded or
/// is still owed back.
CatchIndexRowBadge? hostSaleBadge(AppLocalizations l10n, HostSale sale) =>
    switch (sale.status) {
      _ when sale.refundPendingMinor > 0 => CatchIndexRowBadge(
        label: l10n.paymentsPaymentHistoryScreenLabelRefundPending,
        tone: CatchBadgeTone.warning,
      ),
      HostSaleStatus.paid => null,
      HostSaleStatus.partRefunded => CatchIndexRowBadge(
        label: l10n.hostSalesPartRefunded,
        tone: CatchBadgeTone.warning,
      ),
      HostSaleStatus.refunded => CatchIndexRowBadge(
        label: l10n.hostSalesRefunded,
        tone: CatchBadgeTone.danger,
      ),
    };

/// What a sale bought and how many tickets; a form fee buys none.
String hostSaleDetail(AppLocalizations l10n, HostSale sale) =>
    sale.purpose == HostSalePurpose.form
    ? hostSaleItemName(l10n, sale)
    : l10n.hostSalesRowDetail(
        item: hostSaleItemName(l10n, sale),
        tickets: sale.placeCount,
      );

/// What a sale bought, falling back to its kind when the source names
/// nothing.
String hostSaleItemName(AppLocalizations l10n, HostSale sale) =>
    sale.itemName ??
    switch (sale.purpose) {
      HostSalePurpose.publicEvent => l10n.hostSalesItemTicket,
      HostSalePurpose.offer => l10n.hostSalesItemOffer,
      HostSalePurpose.form => l10n.hostSalesItemForm,
    };
