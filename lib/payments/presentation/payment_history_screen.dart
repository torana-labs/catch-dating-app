import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/bookings.dart';
import 'package:catch_dating_app/contexts/payments/data/payment_history_repository.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_body.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_state.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_view_model.dart';
import 'package:catch_dating_app/payments/presentation/payment_receipt_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'payment_receipt_sheet.dart' show PaymentReceiptSheet;

/// Payments and refunds: every payment the guest made, the refunds still on
/// their way, and a receipt for each.
///
/// It watches who is signed in, their payments listener and their own cards
/// for the events paid for, so nothing here refreshes on return.
class PaymentHistoryScreen extends ConsumerWidget {
  const PaymentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final userId = uid.value;
    final history = userId == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(paymentHistoryViewModelProvider(userId)),
          );
    final PaymentHistoryState state;
    if (uid.hasError && userId == null) {
      state = PaymentHistoryState(
        status: PaymentHistoryStatus.error,
        error: uid.error,
        retry: PaymentHistoryRetry.session,
      );
    } else if (userId == null) {
      state = uid.isLoading
          ? const PaymentHistoryState.loading()
          : const PaymentHistoryState.signedOut();
    } else if (history?.value case final value?) {
      state = PaymentHistoryState(
        status: PaymentHistoryStatus.content,
        history: value,
      );
    } else if (history?.error case final error?) {
      state = PaymentHistoryState(
        status: PaymentHistoryStatus.error,
        error: error,
        retry: PaymentHistoryRetry.payments,
      );
    } else {
      state = const PaymentHistoryState.loading();
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('payment-history-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.paymentsHistoryTitle,
          back: CatchTopBarBack(label: l10n.paymentsHistoryBack),
        ),
        body: PaymentHistoryBody(
          state: state,
          onOpen: (row) => unawaited(_openReceipt(context, row)),
          onRetry: (retry) => switch (retry) {
            PaymentHistoryRetry.session => ref.invalidate(uidProvider),
            PaymentHistoryRetry.payments => ref.invalidate(
              watchPaymentsForUserProvider,
            ),
            PaymentHistoryRetry.eventTitles => ref.invalidate(
              watchOwnEventCardsForEventsProvider,
            ),
          },
        ),
      ),
    );
  }

  Future<void> _openReceipt(BuildContext context, PaymentHistoryRow row) {
    final l10n = context.l10n;
    return showCatchBottomSheet<void>(
      context: context,
      builder: (sheetContext) => PaymentReceiptSheet(
        payment: row.payment,
        eventTitle: row.eventTitle,
        onHelp: () {
          Navigator.of(sheetContext).pop();
          showCatchNotice(context, l10n.paymentsHistorySupportMessage);
        },
      ),
    );
  }
}
