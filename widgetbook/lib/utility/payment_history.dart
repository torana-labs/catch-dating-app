import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/payments/domain/payment.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_body.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_screen.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_state.dart';
import 'package:catch_dating_app/payments/presentation/payment_receipt_sheet.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/contract_preview.dart';
import '../support/page_preview.dart';
import 'fixtures.dart';
import 'payment_fixture.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Screen states',
  type: PaymentHistoryScreen,
  path: '[P3 utility surfaces]/Payment history',
)
Widget paymentHistoryScreenStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'PaymentHistoryScreen',
    contractId: 'screen.payments.history',
    children: [
      WidgetbookPageStateCard(
        label: 'uid loading',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            uidStream: widgetbookUtilityLoadingStream<String?>(),
            paymentsStream: Stream.value(widgetbookUtilityPayments),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'uid error',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            uidStream: widgetbookUtilityErrorStream('Auth session failed'),
            paymentsStream: Stream.value(widgetbookUtilityPayments),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'signed out',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            uidStream: Stream<String?>.value(null),
            paymentsStream: Stream.value(widgetbookUtilityPayments),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'payments loading',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            paymentsStream: widgetbookUtilityLoadingStream<List<Payment>>(),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'payments error',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            paymentsStream: widgetbookUtilityErrorStream('Payments failed'),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty history',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            paymentsStream: Stream.value(const <Payment>[]),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'status variants',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            paymentsStream: Stream.value(widgetbookUtilityPayments),
            eventsById: {
              for (final payment in widgetbookUtilityPayments)
                payment.eventId: widgetbookUtilityEventFixture(
                  id: payment.eventId,
                  meetingPoint: widgetbookUtilityEventTitleForPayment(payment),
                  notes: 'Receipt context',
                  latitude: 19.0676,
                  longitude: 72.8227,
                ),
            },
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'event title missing',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            payments: widgetbookUtilityPayments.take(1).toList(),
            paymentsStream: Stream.value(
              widgetbookUtilityPayments.take(1).toList(),
            ),
            eventsById: const {},
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'event titles loading',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            eventsStream: widgetbookUtilityLoadingStream<List<Event>>(),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'event titles error',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookPaymentScope(
            eventsStream: widgetbookUtilityErrorStream<List<Event>>(
              'Event titles failed',
            ),
            child: const PaymentHistoryScreen(),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Body states',
  type: PaymentHistoryBody,
  path: '[P3 utility surfaces]/Payment history',
)
Widget paymentHistoryBodyStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'PaymentHistoryBody',
    contractId: 'screen.payments.history.body',
    children: [
      WidgetbookPageStateCard(
        label: 'status variants',
        child: WidgetbookUtilityDeviceFrame(
          child: PaymentHistoryBody(
            state: PaymentHistoryState(
              status: PaymentHistoryStatus.content,
              history: _paymentHistoryViewModel(widgetbookUtilityPayments),
            ),
            onOpen: (_) {},
            onRetry: (_) {},
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty',
        child: WidgetbookUtilityDeviceFrame(
          child: PaymentHistoryBody(
            state: const PaymentHistoryState(
              status: PaymentHistoryStatus.content,
              history: PaymentHistoryViewModel(rows: []),
            ),
            onOpen: (_) {},
            onRetry: (_) {},
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookUtilityDeviceFrame(
          child: PaymentHistoryBody(
            state: const PaymentHistoryState.loading(),
            onOpen: (_) {},
            onRetry: (_) {},
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Skeleton states',
  type: PaymentHistorySkeleton,
  path: '[P3 utility surfaces]/Payment history',
)
Widget paymentHistorySkeletonStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'PaymentHistorySkeleton',
    contractId: 'screen.payments.history.skeleton',
    children: [
      WidgetbookPageStateCard(
        label: 'loading',
        child: WidgetbookUtilityDeviceFrame(child: PaymentHistorySkeleton()),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Row states',
  type: PaymentHistoryRowTile,
  path: '[P3 utility surfaces]/Payment history',
)
Widget paymentHistoryRowStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'PaymentHistoryRowTile',
    contractId: 'screen.payments.history.row',
    children: [
      for (final row in _paymentHistoryViewModel(
        widgetbookUtilityPayments,
      ).rows)
        WidgetbookPageStateCard(
          label: row.payment.status.name,
          child: WidgetbookUtilityDeviceFrame(
            child: PaymentHistoryRowTile(row: row, onTap: widgetbookNoop),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Receipt states',
  type: PaymentReceiptSheet,
  path: '[P3 utility surfaces]/Payment history',
)
Widget paymentReceiptSheetStates(BuildContext context) {
  final rows = _paymentHistoryViewModel(widgetbookUtilityPayments).rows;
  final failed = rows.firstWhere(
    (row) => row.payment.status == PaymentStatus.refundFailed,
  );
  return WidgetbookPageCatalogFrame(
    title: 'PaymentReceiptSheet',
    contractId: 'screen.payments.history.detail_sheet',
    children: [
      WidgetbookPageStateCard(
        label: 'paid receipt',
        child: WidgetbookUtilitySheetFrame(
          child: PaymentReceiptSheet(
            payment: rows.first.payment,
            eventTitle: rows.first.eventTitle,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'refund needs attention',
        child: WidgetbookUtilitySheetFrame(
          child: PaymentReceiptSheet(
            payment: failed.payment,
            eventTitle: failed.eventTitle,
            onHelp: widgetbookNoop,
          ),
        ),
      ),
    ],
  );
}

PaymentHistoryViewModel _paymentHistoryViewModel(Iterable<Payment> payments) {
  return PaymentHistoryViewModel(
    rows: [
      for (final payment in payments)
        PaymentHistoryRow(
          payment: payment,
          card: GuestEventCard.fromEvent(
            widgetbookUtilityEventFixture(
              id: payment.eventId,
              meetingPoint: widgetbookUtilityEventTitleForPayment(payment),
              notes: null,
              latitude: 19.0676,
              longitude: 72.8227,
            ),
          ),
        ),
    ],
  );
}
