import 'package:catch_host_app/organizer/refunds_section.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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
    final fieldCopy = catchFieldCopy(l10n);
    final summary = state.summary;
    // A part that failed is left out: the notice says why, and a placeholder
    // would look like it is still on its way.
    final failed = state.error != null;
    final page = state.page;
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
                  variant: CatchTextVariant.titleRow,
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
            CatchText(
              state.isCurrentMonth
                  ? l10n.hostSalesNetKickerSoFar
                  : l10n.hostSalesNetKicker,
              variant: CatchTextVariant.labelKicker,
            ),
            if (summary != null)
              net
            else if (!failed)
              CatchSkeleton.content(child: net),
          ],
        ),
      ],
    );

    // What the net is made of: sales, refunds and the provider's fees.
    final breakdown = summary == null && failed
        ? null
        : summary == null
        ? CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var index = 0; index < 4; index++)
                  CatchField.read(
                    copy: fieldCopy,
                    title: CatchSkeleton.sampleRecordTitle,
                    valueText: money(0),
                  ),
              ],
            ),
          )
        : CatchSection(
            key: const ValueKey<String>('host-sales-breakdown'),
            children: [
              CatchField.read(
                copy: fieldCopy,
                key: const ValueKey<String>('host-sales-line-sales'),
                title: l10n.hostSalesLineSales,
                body: l10n.hostSalesLineSalesNote(
                  payments: summary.paymentCount,
                  tickets: summary.placeCount,
                ),
                valueText: money(summary.amountMinor),
              ),
              CatchField.read(
                copy: fieldCopy,
                key: const ValueKey<String>('host-sales-line-refunds'),
                title: l10n.hostSalesLineRefunds,
                valueText: less(summary.refundedMinor),
              ),
              CatchField.read(
                copy: fieldCopy,
                key: const ValueKey<String>('host-sales-line-fees'),
                title: l10n.hostSalesLineFees,
                body: l10n.hostSalesLineFeesNote,
                valueText: less(summary.providerFeeMinor),
              ),
              CatchField.read(
                copy: fieldCopy,
                key: const ValueKey<String>('host-sales-line-net'),
                title: l10n.hostSalesLineNet,
                emphasis: CatchFieldEmphasis.title,
                valueText: money(summary.netMinor),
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
                CatchField.read(
                  copy: fieldCopy,
                  key: ValueKey<String>('host-sales-members-${total.currency}'),
                  title: l10n.hostSalesMembershipsPaid,
                  body: l10n.hostSalesMembershipsNote(
                    payments: total.paymentCount,
                  ),
                  valueText: hostSalesMoney(
                    locale,
                    total.currency,
                    total.paidMinor,
                  ),
                ),
                if (total.receivedMinor != total.paidMinor)
                  CatchField.read(
                    copy: fieldCopy,
                    key: ValueKey<String>(
                      'host-sales-members-received-${total.currency}',
                    ),
                    title: l10n.hostSalesMembershipsReceived,
                    valueText: hostSalesMoney(
                      locale,
                      total.currency,
                      total.receivedMinor,
                    ),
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
            partial: month == state.currentMonth,
          ),
      ],
    );
    final history = failed && state.history.any((item) => item == null)
        ? null
        : CatchSection(
            title: l10n.hostSalesChartTitle,
            children: [
              CatchStack(
                children: [
                  if (state.history.any((item) => item == null))
                    CatchSkeleton.content(child: chart)
                  else
                    chart,
                  CatchText(
                    l10n.hostSalesChartNote,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
                ],
              ),
            ],
          );

    // The month's payments, newest first, with refunds on their own.
    final refunds = state.filter == HostSalesFilter.refunds;
    final payments = CatchStack(
      children: [
        CatchSection(
          title: l10n.hostSalesPaymentsTitle,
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
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: CatchSkeleton.samplePersonName,
                    ),
                    title: CatchSkeleton.samplePersonName,
                    subtitle: CatchSkeleton.sampleSupportingText,
                    meta: CatchSkeleton.sampleContextText,
                    density: CatchIndexRowSize.regular,
                    end: const CatchRowEnd.opens(),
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
          CatchStack(
            direction: CatchStackDirection.row,
            children: [
              CatchButton(
                key: const ValueKey<String>('host-sales-more'),
                label: l10n.hostSalesShowMore,
                variant: CatchButtonVariant.secondary,
                size: CatchButtonSize.md,
                onPressed: () => onAction(HostSalesAction.showMore),
              ),
            ],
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
            onConfirm: (refund) => onConfirmRefund?.call(refund),
          ),
        monthTotal,
        if (state.error != null)
          CatchNotice.inline(
            body: l10n.hostSalesFailed,
            tone: CatchNoticeTone.warning,
            action: CatchNoticeAction(
              label: l10n.hostOrganizerRetry,
              onPressed: () => onAction(HostSalesAction.retry),
            ),
          ),
        ?breakdown,
        ?memberships,
        ?history,
        payments,
      ],
    );
  }
}

/// One payment's row: who paid, the amount, what for and when, and a badge
/// when any of it was refunded.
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
    final amount = hostSalesMoney(locale, currencyCode, sale.amountMinor);
    final detail = l10n.hostSalesRowDetail(
      item: hostSaleItemName(l10n, sale),
      tickets: sale.placeCount,
    );
    return CatchIndexRow(
      leading: CatchAvatar.system(size: CatchAvatarSize.md, name: name),
      title: name,
      subtitle: '$amount · $detail',
      meta: DateFormat.MMMEd(locale).add_jm().format(sale.capturedAt),
      badge: hostSaleBadge(l10n, sale.status),
      density: CatchIndexRowSize.regular,
      end: const CatchRowEnd.opens(),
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
