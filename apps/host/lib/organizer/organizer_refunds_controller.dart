import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_refunds_controller.g.dart';

/// The refunds an organizer still has to make by hand, as the server last
/// reported them, and the one being confirmed. Whoever sees sales may read
/// them; the callable lets only the owner confirm one.
@immutable
class OrganizerRefundsState {
  const OrganizerRefundsState({
    required this.refunds,
    this.confirmingPaymentId,
    this.error,
  });

  /// Oldest due first.
  final List<OrganizerRefund> refunds;

  /// The payment whose refund is being confirmed; null when none is.
  final String? confirmingPaymentId;

  /// The last confirm failed; [refunds] are the ones the server last
  /// reported.
  final Object? error;

  bool get confirming => confirmingPaymentId != null;
}

/// A refund comes due while Today or Sales is hidden, so every return reads
/// them again.
@riverpod
class OrganizerRefundsController extends _$OrganizerRefundsController {
  @override
  Future<OrganizerRefundsState> build(String organizerId) async {
    final lease = ref.retain(CachePolicies.hostCustomerRecords);
    final refunds = await _repository.list(organizerId: organizerId);
    if (ref.mounted) lease.markFetched(ref.read(appClockProvider).now());
    return OrganizerRefundsState(refunds: refunds);
  }

  OrganizerRefundsRepository get _repository =>
      ref.read(organizerRefundsRepositoryProvider);

  /// Records that the organizer refunded [refund]'s guest in their own
  /// provider dashboard, then shows the refunds still to make. One confirm
  /// runs at a time.
  Future<void> confirm(OrganizerRefund refund) async {
    final current = state.asData?.value;
    if (current == null || current.confirming) return;
    state = AsyncData(
      OrganizerRefundsState(
        refunds: current.refunds,
        confirmingPaymentId: refund.paymentId,
      ),
    );
    try {
      final refunds = await _repository.confirm(
        organizerId: organizerId,
        refund: refund,
      );
      if (!ref.mounted) return;
      state = AsyncData(OrganizerRefundsState(refunds: refunds));
    } on OrganizerRefundNotPendingException catch (error) {
      // Nothing is left to confirm: it drops out once the list is read
      // again. Only a failed read leaves it, with the error.
      if (!ref.mounted) return;
      final refunds = await _reread();
      if (!ref.mounted) return;
      state = AsyncData(
        refunds == null
            ? OrganizerRefundsState(refunds: current.refunds, error: error)
            : OrganizerRefundsState(refunds: refunds),
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = AsyncData(
        OrganizerRefundsState(refunds: current.refunds, error: error),
      );
    }
  }

  /// The list as the server has it now; null when it cannot be read.
  Future<List<OrganizerRefund>?> _reread() async {
    try {
      return await _repository.list(organizerId: organizerId);
    } on Object {
      return null;
    }
  }
}
