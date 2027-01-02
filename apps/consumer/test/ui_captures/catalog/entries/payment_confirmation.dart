// Review captures for the page after paying: the ticket, the checkout that
// still waits, and money that gave no place. Synthetic names and ids only.

import 'dart:async';

import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_consumer_app/payments/payment_confirmation_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_view_model.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/event_success_companion_capture.dart';

final _event = EventSuccessCompanionFixtures.racketEvent;

const _paid = PaymentConfirmationData(
  paymentId: 'pay-0001',
  orderId: 'order-0001',
  amountInPaise: 120000,
  currency: 'INR',
  eventId: 'paid-event',
  provider: 'razorpay',
);

final _waiting = PaymentConfirmationData(
  paymentId: 'pay-0001',
  orderId: 'order-0001',
  amountInPaise: 120000,
  currency: 'INR',
  eventId: 'paid-event',
  provider: 'razorpay',
  status: PaymentStatus.pending,
  checkoutUrl: Uri.parse('https://example.com/checkout'),
);

final paymentConfirmationCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'payment_confirmation_ticket',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [..._reads(), eventTicketCodeCapture],
    builder: (context) => const PaymentConfirmationScreen(data: _paid),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_code_error',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      ..._reads(),
      eventTicketCodeProvider.overrideWith(
        (ref, eventId) => throw StateError('code failed'),
      ),
    ],
    builder: (context) => const PaymentConfirmationScreen(data: _paid),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_loading',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(event: () => const Stream.empty()),
    builder: (context) => const PaymentConfirmationScreen(data: _paid),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_error',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(
      event: () => Stream.error(StateError('event failed')),
    ),
    builder: (context) => const PaymentConfirmationScreen(data: _paid),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_missing_event',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(event: () => Stream.value(null)),
    builder: (context) => const PaymentConfirmationScreen(data: _paid),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_waiting',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(),
    builder: (context) => PaymentConfirmationScreen(data: _waiting),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_declined',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(payment: PaymentStatus.failed),
    builder: (context) => PaymentConfirmationScreen(data: _waiting),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_booking_failed',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(
      payment: PaymentStatus.refunded,
      bookingFailed: true,
    ),
    builder: (context) => PaymentConfirmationScreen(data: _waiting),
  ),
  ScreenCaptureEntry(
    id: 'payment_confirmation_canceled',
    routeIds: const <String>['paymentConfirmationScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reads(payment: PaymentStatus.refunded),
    builder: (context) => PaymentConfirmationScreen(data: _waiting),
  ),
  ScreenCaptureEntry(
    id: 'payment_return_loading',
    routeIds: const <String>['paymentReturnScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _returned(
      () => Completer<PaymentConfirmationData>().future,
    ),
    builder: (context) =>
        const PaymentReturnScreen(eventId: 'paid-event', paymentId: 'pay-0001'),
  ),
  ScreenCaptureEntry(
    id: 'payment_return_error',
    routeIds: const <String>['paymentReturnScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _returned(() => throw StateError('status failed')),
    builder: (context) =>
        const PaymentReturnScreen(eventId: 'paid-event', paymentId: 'pay-0001'),
  ),
  ScreenCaptureEntry(
    id: 'payment_return_refund_pending',
    routeIds: const <String>['paymentReturnScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _returned(
      () async => const PaymentConfirmationData(
        paymentId: 'pay-0001',
        orderId: 'order-0001',
        amountInPaise: 120000,
        currency: 'INR',
        eventId: 'paid-event',
        provider: 'razorpay',
        status: PaymentStatus.refundFailed,
        returnOutcome: PaymentReturnOutcome.refundPending,
      ),
    ),
    builder: (context) =>
        const PaymentReturnScreen(eventId: 'paid-event', paymentId: 'pay-0001'),
  ),
];

List<Object> _returned(Future<PaymentConfirmationData> Function() read) =>
    <Object>[
      ..._reads(),
      paymentReturnProvider(
        eventId: 'paid-event',
        paymentId: 'pay-0001',
      ).overrideWith((ref) => read()),
    ];

List<Object> _reads({
  Stream<Event?> Function()? event,
  PaymentStatus payment = PaymentStatus.pending,
  bool bookingFailed = false,
}) => <Object>[
  watchEventProvider(
    'paid-event',
  ).overrideWith((ref) => event?.call() ?? Stream.value(_event)),
  watchOrganizerProvider(_event.organizerId).overrideWith(
    (ref) => Stream.value(
      buildOrganizer(id: _event.organizerId, name: 'Lantern Lane Social'),
    ),
  ),
  watchPaymentProvider('pay-0001').overrideWith(
    (ref) => Stream.value(
      Payment(
        id: 'pay-0001',
        userId: 'guest',
        orderId: 'order-0001',
        paymentId: 'pay-0001',
        eventId: 'paid-event',
        amount: 120000,
        status: payment,
        signUpFailed: bookingFailed,
        createdAt: DateTime(2026, 6, 19, 9),
      ),
    ),
  ),
];
