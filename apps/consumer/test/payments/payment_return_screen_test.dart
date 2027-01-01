import 'dart:async';

import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_bookings/domain/event_check_in_qr_payload.dart';
import 'package:catch_consumer_app/payments/payment_confirmation_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_view_model.dart';
import 'package:catch_events/data/event_callable_responses.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/attendee_event_share_controller.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/analytics_test_helpers.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _paymentId = 'pp_0123456789abcdef0123456789abcdef';

PaymentConfirmationData _data(
  PaymentStatus status, {
  String provider = 'khalti',
}) => PaymentConfirmationData(
  paymentId: _paymentId,
  orderId: _paymentId,
  amountInPaise: 60000,
  currency: 'NPR',
  eventId: 'event-1',
  provider: provider,
  status: status,
);

Future<void> _pumpReturn(
  WidgetTester tester, {
  required Future<PaymentConfirmationData> Function() payment,
  String paymentId = _paymentId,
  bool settle = true,
}) async {
  final shown = buildEvent(priceInPaise: 60000);
  await tester.pumpWidget(
    ProviderScope(
      // The screen's Check again owns retries, not Riverpod's backoff.
      retry: (_, _) => null,
      overrides: [
        paymentReturnProvider(
          eventId: shown.id,
          paymentId: paymentId,
        ).overrideWith((ref) => payment()),
        watchEventProvider(shown.id).overrideWith((ref) => Stream.value(shown)),
        watchOrganizerProvider(
          shown.organizerId,
        ).overrideWith((ref) => Stream.value(buildOrganizer())),
        attendeeEventShareActionsProvider.overrideWithValue(
          const _TestAttendeeEventShareActions(),
        ),
        eventTicketCodeProvider.overrideWith(
          (ref, eventId) => Future.value(
            EventTicketQrPayload(eventId: eventId, ticketCode: 'TK-0001-AA'),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: PaymentReturnScreen(eventId: shown.id, paymentId: paymentId),
      ),
    ),
  );
  // The loading skeleton animates, so a read still waiting cannot settle.
  if (settle) {
    await pumpFeatureUi(tester);
  } else {
    await tester.pump();
    await tester.pump();
  }
}

/// The ledger as the server answers for a guest who came back from paying.
PaymentRepository _ledger({required bool admitted, String? status}) {
  final functions = TestFirebaseFunctions();
  functions.callables['managePublicEventCheckout'] =
      TestHttpsCallable('managePublicEventCheckout')
        ..onCall = (_) async => {
          'quote': null,
          'payment': {
            'paymentId': _paymentId,
            'status': status ?? (admitted ? 'admitted' : 'checkoutReady'),
            'amountPaise': 60000,
            'currency': 'NPR',
            'mode': 'test',
            'refundedAmountPaise': 0,
            'expiresAtMillis': DateTime(2100).millisecondsSinceEpoch,
            'checkout': null,
            'cancellationReason': null,
            'cancellationPolicy': {
              'refundDeadlineMillis': 50,
              'eventStartsAtMillis': 100,
            },
            'cancellationQuote': null,
            'eventId': 'event-1',
            'eventName': 'Sunday Run',
            'startTimeMillis': 100,
          },
          'admission': admitted
              ? {
                  'eventId': 'event-1',
                  'attendeeId': 'attendee-1',
                  'status': 'registered',
                }
              : null,
          'serverTimeMillis': 1,
        };
  return PaymentRepository(functions);
}

void main() {
  for (final (status, title, message) in [
    (
      'refundPending',
      'Refund pending',
      'You don’t have a place. Your refund may still be on its way.',
    ),
    ('refunded', 'Refunded', null),
    (
      'cancelled',
      'Booking canceled',
      'Your booking is canceled. No refund applies under its cancellation '
          'policy.',
    ),
    (
      'reviewRequired',
      'We couldn’t check your payment',
      'We couldn’t confirm your payment. Contact support.',
    ),
  ]) {
    testWidgets('a return link says what became of a $status payment', (
      tester,
    ) async {
      final data = await _ledger(
        admitted: false,
        status: status,
      ).organizerPaymentReturn(eventId: 'event-1', paymentId: _paymentId);
      await _pumpReturn(tester, payment: () async => data);
      expect(find.text(title), findsWidgets);
      if (message != null) expect(find.text(message), findsOneWidget);
      // That history has no payments to organizers.
      expect(find.text('View payment history'), findsNothing);
      expect(find.textContaining('payment history'), findsNothing);
    });
  }

  for (final (admitted, steps) in [
    (true, [AnalyticsEvents.eventBooked]),
    (false, <String>[]),
  ]) {
    test('coming back with admitted $admitted records $steps', () async {
      final analytics = RecordingAnalyticsReporter();
      final container = ProviderContainer(
        overrides: [
          appAnalyticsProvider.overrideWithValue(analytics.guestAnalytics),
          paymentRepositoryProvider.overrideWithValue(
            _ledger(admitted: admitted),
          ),
        ],
      );
      addTearDown(container.dispose);
      final payment = paymentReturnProvider(
        eventId: 'event-1',
        paymentId: _paymentId,
      );
      container.listen(payment, (_, _) {});
      await container.read(payment.future);
      expect(analytics.names, steps);
    });
  }

  testWidgets('waits on the loading screen while the payment is read', (
    tester,
  ) async {
    final pending = Completer<PaymentConfirmationData>();
    await _pumpReturn(tester, payment: () => pending.future, settle: false);
    expect(find.byType(PaymentConfirmationLoadingScreen), findsOneWidget);
    expect(find.byType(PaymentConfirmationScreen), findsNothing);
  });

  testWidgets('an admitted payment shows the ticket', (tester) async {
    await _pumpReturn(
      tester,
      payment: () async => _data(PaymentStatus.completed),
    );
    expect(find.text("You're in."), findsOneWidget);
    expect(find.text(_paymentId), findsOneWidget);
    expect(find.text('Your payment isn’t finished'), findsNothing);
  });

  for (final (provider, name) in [
    ('esewa', 'eSewa'),
    ('stripe', 'Stripe'),
    ('', 'Checkout'),
  ]) {
    testWidgets('a pending payment is named "$name"', (tester) async {
      await _pumpReturn(
        tester,
        payment: () async => _data(PaymentStatus.pending, provider: provider),
      );
      expect(find.textContaining('Finish paying in $name'), findsOneWidget);
    });
  }

  testWidgets('a pending payment shows the checkout still waiting', (
    tester,
  ) async {
    await _pumpReturn(
      tester,
      payment: () async => _data(PaymentStatus.pending),
    );
    expect(find.text('Your payment isn’t finished'), findsOneWidget);
    expect(find.textContaining('Finish paying in Khalti'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text("You're in."), findsNothing);
    expect(find.text('View payment history'), findsOneWidget);
  });

  testWidgets('a failed payment shows the event with what went wrong', (
    tester,
  ) async {
    await _pumpReturn(tester, payment: () async => _data(PaymentStatus.failed));
    expect(find.text('Payment not completed'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text(buildEvent().title), findsWidgets);
    expect(find.text("You're in."), findsNothing);
  });

  testWidgets('a cancelled booking cannot celebrate', (tester) async {
    await _pumpReturn(
      tester,
      payment: () async => _data(PaymentStatus.refunded),
    );
    expect(find.text('Booking canceled'), findsWidgets);
    expect(find.text("You're in."), findsNothing);
  });

  testWidgets('a payment that can’t be read is never called failed', (
    tester,
  ) async {
    await _pumpReturn(
      tester,
      payment: () async =>
          throw const PaymentFailedException('Unable to reach checkout.'),
    );
    expect(find.text('Payment failed'), findsNothing);
    expect(find.text('Try payment again'), findsNothing);
    expect(find.textContaining('don’t pay again'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
  });

  testWidgets('another guest’s payment shows an error, not the payment', (
    tester,
  ) async {
    await _pumpReturn(
      tester,
      payment: () async =>
          throw const PaymentFailedException('Payment unavailable.'),
    );
    expect(find.text('We’re still checking your payment'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.text('View payment history'), findsOneWidget);
    expect(find.text(_paymentId), findsNothing);
    expect(find.text("You're in."), findsNothing);
  });

  testWidgets('a link without a payment id shows an error, not the event', (
    tester,
  ) async {
    await _pumpReturn(
      tester,
      paymentId: '',
      payment: () async =>
          throw const PaymentFailedException('This payment link is not valid.'),
    );
    expect(find.text('We’re still checking your payment'), findsOneWidget);
    expect(find.text('View payment history'), findsOneWidget);
    expect(find.text("You're in."), findsNothing);
  });
}

class _TestAttendeeEventShareActions implements AttendeeEventShareActions {
  const _TestAttendeeEventShareActions();

  @override
  Future<CreateEventInviteLinkCallableResponse> createInviteLink({
    required String eventId,
    required bool isExternalEvent,
    required String label,
  }) async => CreateEventInviteLinkCallableResponse(
    inviteLinkId: 'invite-link-payment-return',
    inviteToken: 'v2_invite-link-payment-return_test-token',
    eventId: eventId,
    label: label,
    source: 'consumer_app',
  );

  @override
  Future<void> recordShareIntent({
    required String eventId,
    required String inviteLinkId,
  }) async {}
}
