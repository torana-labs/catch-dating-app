import 'dart:async';

import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/sale_sheet.dart';
import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's own sales, a month at a time: what guests paid, what was
/// refunded, the provider's fees and the net, the six months before, and each
/// payment with who made it. Owners only. Catch's charges stay off the app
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
    final Widget body;
    if (scope == null || organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else if (!scope.isOwner) {
      body = HostSalesBody(
        state: HostSalesState(
          isOwner: false,
          currencyCode: currencyCodeForCityName(organizer.location),
          month: _month,
          currentMonth: _currentMonth,
          filter: _filter,
        ),
        onAction: (_) {},
        onOpenSale: (_) {},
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
      final history = [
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
      final currencyCode = currencyCodeForCityName(organizer.location);
      final state = HostSalesState(
        isOwner: true,
        currencyCode: currencyCode,
        month: _month,
        currentMonth: _currentMonth,
        filter: _filter,
        summary: summary.value,
        history: history,
        memberships: memberships.value,
        page: page.value,
        error: page.error ?? summary.error ?? memberships.error,
      );
      body = HostSalesBody(
        state: state,
        onAction: (action) => _act(action, organizerId),
        onOpenSale: (sale) => unawaited(
          showHostSaleSheet(context, sale: sale, currencyCode: currencyCode),
        ),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-sales-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostSalesTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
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
    }
  }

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
