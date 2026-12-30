import 'package:catch_host_app/organizer/refunds_section.dart';
import 'package:catch_host_app/organizer/sales_line_row.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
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
    // The totals, the months before and the memberships are all figures: when
    // the month's own fail, one row speaks for the three. A part that fails
    // alone keeps its place and says so there.
    final totalsFailed = state.failed.contains(HostSalesPart.totals);
    final page = state.page;
    void retry() => onAction(HostSalesAction.retry);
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
            else if (!totalsFailed)
              CatchSkeleton.content(child: net),
            if (summary != null || !totalsFailed)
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
    final breakdown = summary == null && totalsFailed
        ? CatchSection.failed(
            key: const ValueKey<String>('host-sales-failed'),
            message: l10n.loadFailedYourNumbers,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: retry,
          )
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
        : CatchSection(
            key: const ValueKey<String>('host-sales-breakdown'),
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
                state.currencyCode == 'INR' ? l10n.hostSalesLineFeesNote : null,
              ),
            ],
          );

    // Memberships renew on their own, so they stay out of the net above.
    final memberships = switch (CatchFilled.of(
      state.memberships ?? const <HostMembershipSales>[],
    )) {
      final totals? => CatchSection(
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
      ),
      null
          when !totalsFailed &&
              state.failed.contains(HostSalesPart.memberships) =>
        CatchSection.failed(
          key: const ValueKey<String>('host-sales-memberships-failed'),
          title: l10n.hostSalesMembershipsTitle,
          message: l10n.loadFailedYourMemberships,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: retry,
        ),
      null => null,
    };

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
    final history = totalsFailed
        ? null
        : state.failed.contains(HostSalesPart.history)
        ? CatchSection.failed(
            key: const ValueKey<String>('host-sales-history-failed'),
            title: l10n.hostSalesChartTitle,
            message: l10n.loadFailedYourSales,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: retry,
          )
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
        if (page == null && state.failed.contains(HostSalesPart.payments))
          CatchSection.failed(
            key: const ValueKey<String>('host-sales-payments-failed'),
            message: l10n.loadFailedYourSales,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: retry,
          )
        else if (page == null)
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
        else
          CatchSection(
            key: const ValueKey<String>('host-sales-payments'),
            whenEmpty: refunds
                ? CatchEmptyReason.fillsItself(
                    title: l10n.emptySalesRefundsNoneTitle(month: monthName),
                  )
                : CatchEmptyReason.noMatch(
                    title: l10n.emptySalesAMonthWithNoneTitle(month: monthName),
                    clear: CatchEmptyAction(
                      label: DateFormat.MMMM(
                        locale,
                      ).format(state.month.previous.firstDay),
                      onPressed: () => onAction(HostSalesAction.previousMonth),
                    ),
                  ),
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

    // Guests waiting for money come before what was earned. Refunds that
    // can't be read say so; while they load, or with none, nothing shows.
    final toMake = state.refunds ?? const <OrganizerRefund>[];
    final refundsToMake = state.refunds == null && state.refundsError != null
        ? CatchSection.failed(
            key: const ValueKey<String>('host-sales-refunds-unreadable'),
            title: l10n.hostOrganizerRefundsTitle,
            message: l10n.loadFailedRefundsToMake,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: () => onAction(HostSalesAction.retryRefunds),
          )
        : toMake.isEmpty
        ? null
        : OrganizerRefundsSection(
            refunds: toMake,
            now: state.now ?? state.currentMonth.firstDay,
            confirming: state.confirmingRefundId != null,
            failed: state.refundsError != null,
            ownerName: state.ownerName,
            onConfirm: state.isOwner
                ? (refund) => onConfirmRefund?.call(refund)
                : null,
          );
    if (state.nothingYet) {
      return CatchPageBody.screen(
        body: CatchEmptyState.because(
          CatchEmptyReason.fillsItself(
            title: l10n.hostSalesNothingTitle,
            message: l10n.hostSalesNothingBody,
          ),
          key: const ValueKey<String>('host-sales-nothing'),
          icon: CatchIcons.payment,
        ),
        children: [?refundsToMake],
      );
    }
    return CatchPageBody.screen(
      children: [
        ?refundsToMake,
        monthTotal,
        breakdown,
        ?memberships,
        ?history,
        payments,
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
