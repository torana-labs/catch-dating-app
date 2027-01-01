import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_host_app/forms/form_payment_labels.dart';
import 'package:catch_host_app/forms/form_payments_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A form's fee payments in board order: what the list holds, the status
/// filter with Refresh, one row per payment (amount, live or test, status
/// and when it started), then the way to the rest.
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
      children: [
        CatchText(l10n.hostFormPaymentsHelp, tone: CatchTextTone.secondary),
        CatchRail(
          key: const ValueKey<String>('host-form-payments-filter'),
          label: l10n.hostFormPaymentsTitle,
          children: [
            for (final filter in HostFormPaymentFilter.values)
              CatchChip.choice(
                label: hostFormPaymentFilterText(l10n, filter),
                selected: filter == state.filter,
                mode: CatchChipMode.single,
                onPressed: () => onFilter(filter),
              ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          children: [
            CatchButton(
              key: const ValueKey<String>('host-form-payments-refresh'),
              label: l10n.hostFormPaymentsRefresh,
              leading: CatchIcon(CatchIcons.refresh),
              size: CatchButtonSize.sm,
              variant: CatchButtonVariant.secondary,
              onPressed: state.loading || state.refreshing ? null : onRefresh,
            ),
          ],
        ),
        if (state.loading)
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var row = 0; row < _placeholderRows; row++)
                  CatchIndexRow(
                    title: hostFormPaymentAmountText(0),
                    subtitle: l10n.hostFormPaymentsPending,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                    density: CatchIndexRowSize.compact,
                  ),
              ],
            ),
          )
        else if (state.items.isEmpty)
          CatchEmptyState(
            key: const ValueKey<String>('host-form-payments-empty'),
            icon: CatchIcons.receipt,
            title: filtered
                ? l10n.hostFormPaymentsNoMatches
                : l10n.hostFormPaymentsEmpty,
            message: filtered
                ? l10n.hostFormPaymentsNoMatchesBody
                : l10n.hostFormPaymentsEmptyBody,
          )
        else
          CatchSection(
            more: state.hasMore || state.loadMoreError != null
                ? CatchSectionMore(
                    key: const ValueKey<String>('host-form-payments-more'),
                    label: state.loadMoreError == null
                        ? l10n.hostFormPaymentsMore
                        : l10n.hostFormsTryAgain,
                    status: state.loadingMore
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    error: state.loadMoreError == null
                        ? null
                        : l10n.hostFormsLoadMoreFailed,
                    onPressed: onLoadMore,
                  )
                : null,
            children: [
              for (final payment in state.items)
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
      ],
    );
  }

  static const _placeholderRows = 3;
}
