import 'dart:async';

import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/sale_screen.dart';
import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_host_app/organizer/widgets/sales_title_card.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's own sales, a month at a time: what guests paid, what was
/// refunded, the provider's fees and the net, the six months before, and each
/// payment with who made it, for whoever may see sales. Above them, the
/// refunds still to make by hand, which only the owner marks done. Catch's charges stay off the app
/// (App Store guideline 3.1.3(f)).
class HostSalesScreen extends ConsumerStatefulWidget {
  const HostSalesScreen({super.key, required this.organizerId, this.now});

  final String organizerId;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  @override
  ConsumerState<HostSalesScreen> createState() => _HostSalesScreenState();
}

class _HostSalesScreenState extends ConsumerState<HostSalesScreen> {
  static const _historyMonths = 6;

  late HostSalesMonth _month = HostSalesMonth.of(widget.now ?? DateTime.now());
  HostSalesFilter _filter = HostSalesFilter.all;
  int _limit = HostSalesRepository.pageSize;

  HostSalesMonth get _currentMonth =>
      HostSalesMonth.of(widget.now ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    final Widget body;
    Widget? titleCard;
    String? status;
    if (organizer == null || member == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!member.has(OrganizerPermission.sales)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.sales,
      );
    } else {
      final organizerId = organizer.id;
      final pageProvider = hostSalesPageProvider(
        organizerId: organizerId,
        month: _month,
        filter: _filter,
        limit: _limit,
      );
      final summaryProvider = hostSalesSummaryProvider(
        organizerId: organizerId,
        month: _month,
      );
      // The totals are one read; a sale or refund that reaches the listener
      // adds them up again.
      ref.listen(pageProvider, (previous, next) {
        if (previous?.value != null && next.hasValue) {
          ref.invalidate(summaryProvider);
        }
      });
      final page = catchAsyncStateFromAsyncValue(ref.watch(pageProvider));
      final summary = catchAsyncStateFromAsyncValue(ref.watch(summaryProvider));
      final market = currencyCodeForCityName(organizer.location);
      final sold = summary.value?.currencies ?? const <String>[];
      final currencyCode = sold.isEmpty || sold.contains(market)
          ? market
          : sold.first;
      final months = [
        for (final month in _month.trailing(_historyMonths))
          month == _month
              ? summary.value
              : catchAsyncStateFromAsyncValue(
                  ref.watch(
                    hostSalesSummaryProvider(
                      organizerId: organizerId,
                      month: month,
                    ),
                  ),
                ).value,
      ];
      final memberships = catchAsyncStateFromAsyncValue(
        ref.watch(
          hostMembershipSalesProvider(organizerId: organizerId, month: _month),
        ),
      );
      final refundsRead = catchAsyncStateFromAsyncValue(
        ref.watch(organizerRefundsControllerProvider(organizerId)),
      );
      final refunds = refundsRead.value;
      HostSalesState stateWith(bool? hasSales) => HostSalesState(
        hasSales: hasSales,
        isOwner: member.isOwner,
        ownerName: member.ownerName,
        now: widget.now ?? DateTime.now(),
        refunds: refunds?.refunds,
        refundsError: refunds?.error ?? refundsRead.error,
        confirmingRefundId: refunds?.confirmingPaymentId,
        currencyCode: currencyCode,
        month: _month,
        currentMonth: _currentMonth,
        filter: _filter,
        summary: summary.value?.inCurrency(currencyCode),
        otherSales: [
          for (final code in sold)
            if (code != currencyCode) summary.value!.inCurrency(code),
        ],
        history: [for (final month in months) month?.inCurrency(currencyCode)],
        historyLeavesOut: months.any(
          (month) =>
              month?.currencies.any((code) => code != currencyCode) ?? false,
        ),
        memberships: memberships.value,
        page: page.value,
        error: page.error ?? summary.error ?? memberships.error,
      );
      // Six quiet months say nothing about the seventh, so only then is it
      // worth asking whether anything was ever sold.
      final read = stateWith(null);
      final state = read.quiet && read.isCurrentMonth
          ? stateWith(
              catchAsyncStateFromAsyncValue(
                ref.watch(hostHasSalesProvider(organizerId)),
              ).value,
            )
          : read;
      void act(HostSalesAction action) => _act(action, organizerId);
      // Before anything was ever sold there is nothing to report.
      if (!state.nothingYet) {
        titleCard = HostSalesTitleCard(state: state, onAction: act);
        status = hostSalesStatusText(context, state);
      }
      body = HostSalesBody(
        state: state,
        onAction: act,
        onConfirmRefund: (refund) => unawaited(
          ref
              .read(organizerRefundsControllerProvider(organizerId).notifier)
              .confirm(refund),
        ),
        onOpenSale: (sale) => unawaited(openHostSale(context, sale: sale)),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-sales-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostSalesTitle,
          status: status,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        titleCard: titleCard,
        body: body,
      ),
    );
  }

  void _act(HostSalesAction action, String organizerId) {
    switch (action) {
      case HostSalesAction.previousMonth:
        setState(() {
          _month = _month.previous;
          _limit = HostSalesRepository.pageSize;
        });
      case HostSalesAction.nextMonth:
        if (_month.compareTo(_currentMonth) >= 0) return;
        setState(() {
          _month = _month.next;
          _limit = HostSalesRepository.pageSize;
        });
      case HostSalesAction.showAll:
        setState(() {
          _filter = HostSalesFilter.all;
          _limit = HostSalesRepository.pageSize;
        });
      case HostSalesAction.showRefunds:
        setState(() {
          _filter = HostSalesFilter.refunds;
          _limit = HostSalesRepository.pageSize;
        });
      case HostSalesAction.showMore:
        setState(() => _limit += HostSalesRepository.pageSize);
      case HostSalesAction.retry:
        _retry(organizerId);
      case HostSalesAction.retryRefunds:
        _retryRefunds(organizerId);
    }
  }

  void _retryRefunds(String organizerId) =>
      ref.invalidate(organizerRefundsControllerProvider(organizerId));

  void _retry(String organizerId) => ref
    ..invalidate(
      hostSalesPageProvider(
        organizerId: organizerId,
        month: _month,
        filter: _filter,
        limit: _limit,
      ),
    )
    ..invalidate(
      hostSalesSummaryProvider(organizerId: organizerId, month: _month),
    )
    ..invalidate(
      hostMembershipSalesProvider(organizerId: organizerId, month: _month),
    );
}
