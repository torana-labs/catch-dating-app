import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_host_app/forms/form_payment_labels.dart';
import 'package:catch_host_app/forms/form_payments_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A form's fee payments in board order: what the list holds, the status
/// filter with Refresh, one row per payment (amount, live or test, status
/// and when it started), then Load more.
class HostFormPaymentsBody extends StatelessWidget {
  const HostFormPaymentsBody({
    super.key,
    required this.state,
    required this.onFilter,
    required this.onRefresh,
    required this.onOpen,
    required this.onLoadMore,
  });

  final HostFormPaymentsViewState state;
  final ValueChanged<HostFormPaymentFilter> onFilter;
  final VoidCallback onRefresh;
  final ValueChanged<HostFormPaymentRecord> onOpen;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filtered = state.filter != HostFormPaymentFilter.all;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: switch (state) {
        HostFormPaymentsViewState(:final error?) => CatchLocalizedErrorState(
          error,
          title: l10n.loadFailedPayments,
          context: AppErrorContext.forms,
          onRetry: onRefresh,
        ),
        _
            when state.loading ||
                state.items.isNotEmpty ||
                state.loadMoreError != null =>
          null,
        _ when filtered => CatchEmptyState.because(
          key: const ValueKey<String>('host-form-payments-empty'),
          CatchEmptyReason.noMatch(
            title: l10n.emptyFormPaymentsFilterWithNoMatchTitle,
            clear: CatchEmptyAction(
              label: l10n.emptyEventGuestsLabelWithNoMatchAction,
              onPressed: () => onFilter(HostFormPaymentFilter.all),
            ),
          ),
          icon: CatchIcons.search,
        ),
        _ => CatchEmptyState.because(
          key: const ValueKey<String>('host-form-payments-empty'),
          CatchEmptyReason.fillsItself(
            title: l10n.emptyFormPaymentsTitle,
            message: l10n.emptyFormPaymentsBody,
          ),
          icon: CatchIcons.receipt,
        ),
      },
      children: [
        CatchText(l10n.hostFormPaymentsHelp, tone: CatchTextTone.secondary),
        CatchPageTabBar<HostFormPaymentFilter>.segmented(
          key: const ValueKey<String>('host-form-payments-filter'),
          selected: state.filter,
          size: CatchPageTabBarSize.sm,
          fill: false,
          label: l10n.hostFormPaymentsTitle,
          options: [
            for (final filter in HostFormPaymentFilter.values)
              CatchOption(
                value: filter,
                label: hostFormPaymentFilterText(l10n, filter),
              ),
          ],
          onChanged: onFilter,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          children: [
            CatchChip.filter(
              key: const ValueKey<String>('host-form-payments-refresh'),
              label: l10n.hostFormPaymentsRefresh,
              leading: CatchIcon(CatchIcons.refresh),
              size: CatchChipSize.sm,
              onPressed:
                  state.loading || state.refreshing || state.error != null
                  ? null
                  : onRefresh,
            ),
          ],
        ),
        if (state.loading)
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var row = 0; row < 3; row++)
                  CatchIndexRow(
                    title: l10n.hostFormPaymentsTitle,
                    subtitle: l10n.hostFormPaymentsPending,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                    density: CatchIndexRowSize.compact,
                  ),
              ],
            ),
          ),
        if (CatchFilled.of(state.items) case final payments?)
          CatchSection(
            children: [
              for (final payment in payments)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-form-payment-${payment.paymentId}',
                  ),
                  title:
                      '${hostFormPaymentAmountText(payment.amountPaise, currencyCode: payment.currency)} · '
                      '${payment.mode == HostFormPaymentMode.test ? l10n.hostFormPaymentTest : l10n.hostFormPaymentLive}',
                  titleMaxLines: 3,
                  subtitle: hostFormPaymentStatusText(l10n, payment.status),
                  meta: AppTimeFormatters.dateTime(payment.createdAt.toLocal()),
                  onTap: () => onOpen(payment),
                  density: CatchIndexRowSize.compact,
                  end: const CatchRowEnd.opens(),
                ),
            ],
          ),
        if (state.loadMoreError != null)
          CatchSection.failed(
            message: l10n.loadFailedMorePayments,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onLoadMore,
          )
        else if (state.hasMore && state.items.isNotEmpty)
          CatchButton(
            key: const ValueKey<String>('host-form-payments-more'),
            label: l10n.hostFormsLoadMore,
            variant: CatchButtonVariant.secondary,
            status: state.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            fullWidth: true,
            onPressed: state.loadingMore ? null : onLoadMore,
          ),
      ],
    );
  }
}
