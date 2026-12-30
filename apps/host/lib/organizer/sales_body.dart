import 'package:catch_host_app/organizer/refunds_section.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Sales in board order: refunds still to make, the month and its net, what made it up, the months
/// before it, and every payment in it. The organizer's own money only:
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
    // A market with one provider names it: every sale there runs through it.
    final provider = switch (providersForCurrency(state.currencyCode)) {
      [final only] => only.label,
      _ => null,
    };
    String money(int minor) =>
        hostSalesMoney(locale, state.currencyCode, minor);
    String less(int minor) =>
        minor == 0 ? money(0) : l10n.hostSalesMinus(amount: money(minor));

    // The month, the steps to the months around it, and its net.
    final net = CatchText(
      money(summary?.netMinor ?? 0),
      key: const ValueKey<String>('host-sales-net'),
      variant: CatchTextVariant.displayTitle,
      numeric: true,
    );
    final monthTotal = CatchStack(
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          justify: CatchStackJustify.between,
          align: CatchStackAlign.center,
          children: [
            Flexible(
              child: Semantics(
                label: l10n.hostSalesMonthLabel,
                child: CatchText(
                  monthName,
                  key: const ValueKey<String>('host-sales-month'),
                  variant: CatchTextVariant.displaySection,
                ),
              ),
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              children: [
                CatchIconAction(
                  key: const ValueKey<String>('host-sales-previous'),
                  tooltip: l10n.hostSalesPreviousMonth,
                  size: GeneratedCatchSizeTokens.controlMd,
                  onPressed: () => onAction(HostSalesAction.previousMonth),
                  child: CatchIcon(CatchIcons.back),
                ),
                CatchIconAction(
                  key: const ValueKey<String>('host-sales-next'),
                  tooltip: l10n.hostSalesNextMonth,
                  size: GeneratedCatchSizeTokens.controlMd,
                  status: state.canGoNext
                      ? CatchIconActionStatus.enabled
                      : CatchIconActionStatus.disabled,
                  onPressed: state.canGoNext
                      ? () => onAction(HostSalesAction.nextMonth)
                      : null,
                  child: CatchIcon(CatchIcons.forward),
                ),
              ],
            ),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.none,
          children: [
            if (summary != null)
              net
            else if (!failed)
              CatchSkeleton.content(child: net),
            if (summary != null || !failed)
              CatchText(
                switch ((provider, state.isCurrentMonth)) {
                  (final name?, true) => l10n.hostSalesNetToSoFar(
                    provider: name,
                  ),
                  (final name?, false) => l10n.hostSalesNetTo(provider: name),
                  (null, true) => l10n.hostSalesNetKickerSoFar,
                  (null, false) => l10n.hostSalesNetKicker,
                },
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
      ],
    );

    // What the net is made of: sales, refunds and the provider's fees.
    CatchIndexRow line(String id, String title, String value, [String? note]) =>
        CatchIndexRow(
          key: ValueKey<String>('host-sales-$id'),
          title: title,
          titleMaxLines: 2,
          subtitle: note,
          end: CatchRowEnd.value(value),
          onTap: null,
        );
    final breakdown = summary == null && failed
        ? null
        : summary == null
        ? CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var index = 0; index < 3; index++)
                  line(
                    'loading-$index',
                    CatchSkeleton.sampleRecordTitle,
                    money(0),
                  ),
              ],
            ),
          )
        : CatchSection(
            key: const ValueKey<String>('host-sales-breakdown'),
            children: [
              line(
                'line-sales',
                l10n.hostSalesLineSales,
                money(summary.amountMinor),
                l10n.hostSalesLineSalesNote(
                  payments: summary.paymentCount,
                  tickets: summary.placeCount,
                ),
              ),
              line(
                'line-refunds',
                l10n.hostSalesLineRefunds,
                less(summary.refundedMinor),
              ),
              line(
                'line-fees',
                provider == null
                    ? l10n.hostSalesLineFees
                    : l10n.hostSalesLineProviderFees(provider: provider),
                less(summary.providerFeeMinor),
                state.currencyCode == 'INR' ? l10n.hostSalesLineFeesNote : null,
              ),
            ],
          );

    // Memberships renew on their own, so they stay out of the net above.
    final totals = state.memberships ?? const [];
    final memberships = totals.isEmpty
        ? null
        : CatchSection(
            key: const ValueKey<String>('host-sales-memberships'),
            title: l10n.hostSalesMembershipsTitle,
            children: [
              for (final total in totals) ...[
                line(
                  'members-${total.currency}',
                  l10n.hostSalesMembershipsPaid,
                  hostSalesMoney(locale, total.currency, total.paidMinor),
                  l10n.hostSalesMembershipsNote(payments: total.paymentCount),
                ),
                if (total.receivedMinor != total.paidMinor)
                  line(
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
                  currencyCode: state.currencyCode,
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
            action: CatchNoticeAction(
              label: l10n.hostOrganizerRetry,
              onPressed: () => onAction(HostSalesAction.retryRefunds),
            ),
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
          monthTotal,
          if (failed)
            CatchNotice.inline(
              key: const ValueKey<String>('host-sales-failed'),
              title: l10n.hostSalesFailed,
              body: l10n.hostSalesFailedBody,
              tone: CatchNoticeTone.warning,
              action: CatchNoticeAction(
                label: l10n.hostOrganizerRetry,
                onPressed: () => onAction(HostSalesAction.retry),
              ),
            ),
          ?breakdown,
          ?memberships,
          ?history,
          if (page != null || !failed) payments,
        ],
      ],
    );
  }
}

/// One payment's row: who paid, what for, when and whether any of it was
/// refunded, with the amount at its end.
class HostSaleRow extends StatelessWidget {
  const HostSaleRow({
    super.key,
    required this.sale,
    required this.currencyCode,
    required this.onOpen,
  });

  final HostSale sale;
  final String currencyCode;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final name = sale.guestName ?? l10n.hostSalesGuest;
    final date = DateFormat.MMMd(
      locale,
    ).addPattern(DateFormat.jm(locale).pattern, ', ').format(sale.capturedAt);
    final refund = hostSaleBadge(l10n, sale.status);
    return CatchIndexRow(
      title: name,
      titleMaxLines: 2,
      subtitle: l10n.hostSalesRowDetail(
        item: hostSaleItemName(l10n, sale),
        tickets: sale.placeCount,
      ),
      meta: refund == null
          ? date
          : l10n.hostSalesRowRefund(date: date, status: refund.label),
      end: CatchRowEnd.value(
        hostSalesMoney(locale, currencyCode, sale.amountMinor),
      ),
      onTap: onOpen,
    );
  }
}

/// The refund badge a sale carries, or null when none of it was refunded.
CatchIndexRowBadge? hostSaleBadge(
  AppLocalizations l10n,
  HostSaleStatus status,
) => switch (status) {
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

/// What a sale bought, falling back to its kind when the source names
/// nothing.
String hostSaleItemName(AppLocalizations l10n, HostSale sale) =>
    sale.itemName ??
    switch (sale.purpose) {
      HostSalePurpose.publicEvent => l10n.hostSalesItemTicket,
      HostSalePurpose.offer => l10n.hostSalesItemOffer,
      HostSalePurpose.form => l10n.hostSalesItemForm,
    };
