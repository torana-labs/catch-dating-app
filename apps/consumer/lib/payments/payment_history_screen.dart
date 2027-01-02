import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart';
import 'package:catch_consumer_app/payments/payment_history_body.dart';
import 'package:catch_consumer_app/payments/payment_history_state.dart';
import 'package:catch_consumer_app/payments/payment_history_view_model.dart';
import 'package:catch_consumer_app/payments/payment_receipt_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
          onSignIn: () => context.go(
            signInLocation(from: Routes.paymentHistoryScreen.path),
          ),
          onFindEvents: () => context.go(Routes.exploreScreen.path),
          onOpen: (row) => unawaited(
            _openReceipt(
              context,
              row,
              openHelpPage: switch (AppConfig.helpUrl) {
                final helpUrl? =>
                  () => ref
                      .read(externalLinkControllerProvider)
                      .openExternal(helpUrl),
                null => null,
              },
            ),
          ),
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

  Future<void> _openReceipt(
    BuildContext context,
    PaymentHistoryRow row, {
    required Future<bool> Function()? openHelpPage,
  }) {
    final l10n = context.l10n;
    return showCatchBottomSheet<void>(
      context: context,
      builder: (sheetContext) => PaymentReceiptSheet(
        payment: row.payment,
        eventTitle: row.eventTitle,
        eventTime: row.card?.startTime,
        onHelp: () {
          Navigator.of(sheetContext).pop();
          unawaited(
            _openHelp(
              context,
              openHelpPage,
              l10n.paymentsHistorySupportMessage,
            ),
          );
        },
      ),
    );
  }

  /// Opens the help page; where there is none or it cannot open, says how to
  /// reach support with this receipt's IDs instead.
  Future<void> _openHelp(
    BuildContext context,
    Future<bool> Function()? openHelpPage,
    String fallback,
  ) async {
    var opened = false;
    if (openHelpPage != null) {
      try {
        opened = await openHelpPage();
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && context.mounted) showCatchNotice(context, fallback);
  }
}
