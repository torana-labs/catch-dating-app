import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_host_app/forms/form_payment_labels.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/host_form_payments_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A form's fee payments in board order: what the list holds, the status
/// filter, one row per payment (amount, live or test, status and when it
/// started), then the way to the rest.
class HostFormPaymentsBody extends StatelessWidget {
  const HostFormPaymentsBody({
    super.key,
    required this.data,
    required this.filter,
    required this.onFilter,
    required this.onOpen,
    required this.onLoadMore,
  });

  /// The payments in [filter], newest first.
  final CatchData<HostFormPaymentsState> data;
  final HostFormPaymentFilter filter;
  final ValueChanged<HostFormPaymentFilter> onFilter;
  final ValueChanged<HostFormPaymentRecord> onOpen;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filtered = filter != HostFormPaymentFilter.all;
    return CatchDataBody<HostFormPaymentsState>(
      data: data,
      sample: hostFormPaymentsSample,
      header: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchText(l10n.hostFormPaymentsHelp, tone: CatchTextTone.secondary),
          CatchRail(
            key: const ValueKey<String>('host-form-payments-filter'),
            label: l10n.hostFormPaymentsTitle,
            children: [
              for (final option in HostFormPaymentFilter.values)
                CatchChip.selectable(
                  label: hostFormPaymentFilterText(l10n, option),
                  selected: option == filter,
                  contractExemption:
                      'A filter of this list; nothing is stored.',
                  onChanged: (_) => onFilter(option),
                ),
            ],
          ),
        ],
      ),
      sectionsBuilder: (page) => [
        if (page.items.isEmpty)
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
            more: page.hasMore
                ? CatchSectionMore(
                    key: const ValueKey<String>('host-form-payments-more'),
                    label: page.loadMoreError == null
                        ? l10n.hostFormPaymentsMore
                        : l10n.sharedActionTryAgain,
                    status: page.loadingMore
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    error: page.loadMoreError == null
                        ? null
                        : l10n.hostFormsLoadMoreFailed,
                    onPressed: onLoadMore,
                  )
                : null,
            children: [
              for (final payment in page.items)
                CatchLinkRow(
                  key: ValueKey<String>(
                    'host-form-payment-${payment.paymentId}',
                  ),
                  title:
                      '${hostFormPaymentAmountText(payment.amountPaise, currencyCode: payment.currency)} · '
                      '${payment.mode == HostFormPaymentMode.test ? l10n.hostFormPaymentTest : l10n.hostFormPaymentLive}',
                  support:
                      '${hostFormPaymentStatusText(l10n, payment.status)}\n'
                      '${AppTimeFormatters.dateTime(payment.createdAt.toLocal())}',
                  onTap: () => onOpen(payment),
                ),
            ],
          ),
      ],
    );
  }
}
