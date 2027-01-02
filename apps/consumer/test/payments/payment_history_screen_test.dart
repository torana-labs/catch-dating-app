import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart';
import 'package:catch_consumer_app/payments/payment_history_body.dart';
import 'package:catch_consumer_app/payments/payment_history_keys.dart';
import 'package:catch_consumer_app/payments/payment_history_screen.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Wraps [child] in a MaterialApp with an iPhone SE-sized surface so that
/// bottom sheets don't overflow during tests.
Widget _wrapPhoneSized(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    builder: catchNoticeOverlayBuilder,
    home: SizedBox(width: 375, height: 812, child: child),
  );
}

void main() {
  group('PaymentHistoryScreen', () {
    for (final item in [
      (PaymentCancellationRefundState.pending, 25000, 0, 'Refund pending'),
      (
        PaymentCancellationRefundState.complete,
        12500,
        12500,
        'Partially refunded',
      ),
      (PaymentCancellationRefundState.complete, 0, 0, 'Booking canceled'),
      (
        PaymentCancellationRefundState.reviewRequired,
        25000,
        0,
        'Refund needs review',
      ),
    ]) {
      testWidgets('renders cancellation state ${item.$4}', (tester) async {
        if (item.$1 == PaymentCancellationRefundState.reviewRequired) {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }

        final payment =
            _payment(
              id: 'pay-cancelled',
              orderId: 'order-1',
              eventId: 'event-1',
              status: PaymentStatus.completed,
              createdAt: DateTime(2026, 5),
            ).copyWith(
              cancellationRefund: PaymentCancellationRefund(
                state: item.$1,
                targetAmountMinor: item.$2,
                confirmedAmountMinor: item.$3,
              ),
            );
        await _pumpPaymentHistory(
          tester,
          payments: [payment],
          events: {'event-1': buildEvent()},
        );
        expect(find.textContaining(item.$4), findsOneWidget);
        expect(find.text('Paid'), findsNothing);
        expect(tester.takeException(), isNull);
        if (item.$1 == PaymentCancellationRefundState.reviewRequired) {
          await tester.tap(
            find.byKey(PaymentHistoryKeys.paymentTile('pay-cancelled')),
          );
          await _pumpPaymentSheet(tester);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('shows booking failure details for sign-up failures', (
      tester,
    ) async {
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-1',
            orderId: 'order-1',
            eventId: 'event-1',
            status: PaymentStatus.completed,
            signUpFailed: true,
            createdAt: DateTime(2025, 1, 2),
          ),
        ],
        events: {'event-1': buildEvent()},
      );

      expect(find.text('Payments and refunds'), findsOneWidget);
      expect(find.textContaining('Booking failed'), findsOneWidget);
      expect(
        find.textContaining(
          'You don’t have a place. Your refund may still be on its way.',
        ),
        findsOneWidget,
      );
    });

    for (final (state, label, detail) in [
      (
        PaymentCancellationRefundState.pending,
        'Refund pending',
        'You don’t have a place. Your refund may still be on its way.',
      ),
      (
        PaymentCancellationRefundState.complete,
        'Refunded',
        'Your booking didn’t go through. Your payment was refunded.',
      ),
      (
        PaymentCancellationRefundState.reviewRequired,
        'Refund needs review',
        'You don’t have a place, and your refund needs our help. Contact '
            'support.',
      ),
    ]) {
      testWidgets('a booking that never went through was not canceled: '
          '${state.name}', (tester) async {
        final failed = _payment(
          id: 'pay-f',
          orderId: 'order-f',
          eventId: 'event-1',
          status: PaymentStatus.refundFailed,
          signUpFailed: true,
          createdAt: DateTime(2025, 1, 2),
        );
        await _pumpPaymentHistory(
          tester,
          payments: [
            failed.copyWith(
              cancellationRefund: PaymentCancellationRefund(
                state: state,
                targetAmountMinor: 25000,
                confirmedAmountMinor:
                    state == PaymentCancellationRefundState.complete
                    ? 25000
                    : 0,
              ),
            ),
          ],
          events: {'event-1': buildEvent()},
        );
        expect(find.textContaining(label), findsOneWidget);
        expect(find.textContaining(detail), findsWidgets);
        expect(find.textContaining('canceled'), findsNothing);
      });
    }

    testWidgets('a receipt dates only a payment that was made', (tester) async {
      final started = _payment(
        id: 'pay-p',
        orderId: 'order-p',
        eventId: 'event-1',
        status: PaymentStatus.pending,
        createdAt: DateTime(2025, 1, 2, 9),
      );
      Future<void> show(Payment payment) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: PaymentReceiptSheet(payment: payment, eventTitle: 'Run'),
          ),
        ),
      );
      await show(started);
      expect(find.text('Paid on'), findsNothing);
      final paidAt = DateTime(2025, 1, 2, 9, 42);
      await show(
        started.copyWith(status: PaymentStatus.completed, completedAt: paidAt),
      );
      expect(find.text('Paid on'), findsOneWidget);
      expect(find.text(AppTimeFormatters.dateTime(paidAt)), findsOneWidget);
    });

    testWidgets('shows refunded recovery details for sign-up failures', (
      tester,
    ) async {
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-2',
            orderId: 'order-2',
            eventId: 'event-2',
            status: PaymentStatus.refunded,
            signUpFailed: true,
            createdAt: DateTime(2025, 1, 3),
          ),
        ],
        events: {'event-2': buildEvent(id: 'event-2')},
      );

      expect(find.textContaining('Refunded'), findsOneWidget);
      expect(
        find.textContaining(
          'Your booking didn’t go through. Your payment was refunded.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping a payment tile opens detail bottom sheet', (
      tester,
    ) async {
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-3',
            orderId: 'order-3',
            paymentId: 'pay_XYZ789',
            eventId: 'event-3',
            amount: 19900,
            status: PaymentStatus.completed,
            createdAt: DateTime(2025, 2, 10),
          ),
        ],
        events: {'event-3': buildEvent(id: 'event-3')},
      );

      await tester.tap(find.byKey(PaymentHistoryKeys.paymentTile('pay-3')));
      await _pumpPaymentSheet(tester);

      expect(find.text('Payment ID'), findsOneWidget);
      expect(find.text('pay_XYZ789'), findsOneWidget);
      expect(find.text('Order ID'), findsOneWidget);
      expect(find.text('order-3'), findsOneWidget);
      expect(find.text('10 Feb 2025 · 12:00 AM'), findsWidgets);
    });

    testWidgets('detail sheet labels and performs support guidance honestly', (
      tester,
    ) async {
      // No help page in this build: the sheet says how to reach support.
      AppConfig.overrideLegalUrlDefinesForTesting(const {});
      addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-4',
            orderId: 'order-4',
            eventId: 'event-4',
            status: PaymentStatus.completed,
            signUpFailed: true,
            createdAt: DateTime(2025, 3),
          ),
        ],
        events: {'event-4': buildEvent(id: 'event-4')},
      );

      await tester.tap(find.byKey(PaymentHistoryKeys.paymentTile('pay-4')));
      await _pumpPaymentSheet(tester);

      expect(find.text('How to get help with this booking'), findsOneWidget);

      await tester.ensureVisible(
        find.text('How to get help with this booking'),
      );
      await tester.pump();
      await tester.tap(find.text('How to get help with this booking'));
      await pumpFeatureUi(tester);

      // The receipt stays, because support asks for the IDs on it.
      expect(find.byType(PaymentReceiptSheet), findsOneWidget);
      expect(
        find.text(
          'Contact ${Brand.name} support and give them the payment ID and order ID on this receipt.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('help on a receipt opens the help page when there is one', (
      tester,
    ) async {
      AppConfig.overrideLegalUrlDefinesForTesting(const {
        'CATCH_HELP_URL': 'https://example.com/help',
      });
      addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
      final opened = <Uri>[];
      final opening = Completer<void>();
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-5',
            orderId: 'order-5',
            eventId: 'event-5',
            status: PaymentStatus.completed,
            signUpFailed: true,
            createdAt: DateTime(2025, 3),
          ),
        ],
        events: {'event-5': buildEvent(id: 'event-5')},
        launchUrl: (uri, {mode = LaunchMode.platformDefault}) async {
          opened.add(uri);
          await opening.future;
          return true;
        },
      );

      await tester.tap(find.byKey(PaymentHistoryKeys.paymentTile('pay-5')));
      await _pumpPaymentSheet(tester);
      final help = find.text('How to get help with this booking');
      await tester.ensureVisible(help);
      await tester.pump();
      await tester.tap(help);
      await tester.tap(help);
      opening.complete();
      await pumpFeatureUi(tester);

      // A second tap opens nothing more and leaves the page under the sheet.
      expect(opened, [Uri.parse('https://example.com/help')]);
      expect(find.byType(PaymentHistoryScreen), findsOneWidget);
      expect(
        find.textContaining('Contact ${Brand.name} support'),
        findsNothing,
      );
    });

    testWidgets('shows all status badge variants correctly', (tester) async {
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-completed',
            orderId: 'order-c',
            paymentId: 'pay-c',
            eventId: 'event-a',
            amount: 10000,
            status: PaymentStatus.completed,
            createdAt: DateTime(2025, 1, 10),
          ),
          _payment(
            id: 'pay-failed',
            orderId: 'order-f',
            paymentId: 'pay-f',
            eventId: 'event-b',
            amount: 5000,
            status: PaymentStatus.failed,
            createdAt: DateTime(2025, 1, 9),
          ),
          _payment(
            id: 'pay-pending',
            orderId: 'order-p',
            paymentId: 'pay-p',
            eventId: 'event-c',
            amount: 7500,
            status: PaymentStatus.pending,
            createdAt: DateTime(2025, 1, 8),
          ),
        ],
        events: {
          'event-a': buildEvent(id: 'event-a'),
          'event-b': buildEvent(id: 'event-b'),
          'event-c': buildEvent(id: 'event-c'),
        },
      );

      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
    });

    testWidgets(
      'uses batched event titles and labels missing events honestly',
      (tester) async {
        final resolvedEvent = buildEvent(
          id: 'event-resolved',
          startTime: DateTime(2025, 4, 7, 7),
        );

        await _pumpPaymentHistory(
          tester,
          payments: [
            _payment(
              id: 'pay-resolved',
              orderId: 'order-resolved',
              eventId: resolvedEvent.id,
              status: PaymentStatus.completed,
              createdAt: DateTime(2025, 4, 8),
            ),
            _payment(
              id: 'pay-missing',
              orderId: 'order-missing',
              eventId: 'event-missing',
              status: PaymentStatus.completed,
              createdAt: DateTime(2025, 4, 7),
            ),
          ],
          events: {resolvedEvent.id: resolvedEvent},
        );

        expect(find.text(resolvedEvent.title), findsOneWidget);
        expect(find.text('Event name missing'), findsOneWidget);
        expect(find.text('Event booking'), findsNothing);
      },
    );

    testWidgets('keeps event-title loading distinct from missing events', (
      tester,
    ) async {
      final events = StreamController<List<Event>>();
      addTearDown(events.close);

      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-loading',
            orderId: 'order-loading',
            eventId: 'event-loading',
            status: PaymentStatus.completed,
            createdAt: DateTime(2025, 4, 8),
          ),
        ],
        events: const {},
        eventStream: events.stream,
        settle: false,
      );

      // The row holds its place and says nothing about the event yet.
      expect(find.byType(PaymentHistoryRowTile), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('₹')), findsNothing);
      expect(find.text('Event name missing'), findsNothing);

      final resolvedEvent = buildEvent(id: 'event-loading');
      events.add([resolvedEvent]);
      await pumpFeatureUi(tester);
      expect(find.text(resolvedEvent.title), findsOneWidget);
    });

    testWidgets('event-title failure exposes an event-specific retry state', (
      tester,
    ) async {
      await _pumpPaymentHistory(
        tester,
        payments: [
          _payment(
            id: 'pay-error',
            orderId: 'order-error',
            eventId: 'event-error',
            status: PaymentStatus.completed,
            createdAt: DateTime(2025, 4, 8),
          ),
        ],
        events: const {},
        eventStream: Stream.error(StateError('event titles failed')),
      );

      expect(find.text('Event name missing'), findsOneWidget);
      expect(find.text('Some event names didn’t load.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(
        find.byKey(PaymentHistoryKeys.paymentTile('pay-error')),
        findsOneWidget,
      );
    });

    testWidgets('names a refund still on its way above the payments', (
      tester,
    ) async {
      final payment =
          _payment(
            id: 'pay-refunding',
            orderId: 'order-refunding',
            eventId: 'event-refunding',
            status: PaymentStatus.completed,
            createdAt: DateTime(2025, 4, 8),
          ).copyWith(
            cancellationRefund: const PaymentCancellationRefund(
              state: PaymentCancellationRefundState.pending,
              targetAmountMinor: 120000,
              confirmedAmountMinor: 0,
            ),
          );
      await _pumpPaymentHistory(
        tester,
        payments: [payment],
        events: {'event-refunding': buildEvent(id: 'event-refunding')},
      );

      expect(
        find.byKey(const ValueKey<String>('payment-history-refunds')),
        findsOneWidget,
      );
      expect(find.textContaining('refund on its way'), findsOneWidget);
    });

    testWidgets('adds up refunds per currency and leaves none out', (
      tester,
    ) async {
      Payment refunding(String id, String currency, int due) =>
          _payment(
            id: id,
            orderId: 'order-$id',
            eventId: 'event-1',
            status: PaymentStatus.completed,
            createdAt: DateTime(2025, 4, 8),
          ).copyWith(
            currency: currency,
            cancellationRefund: PaymentCancellationRefund(
              state: PaymentCancellationRefundState.pending,
              targetAmountMinor: due,
              confirmedAmountMinor: 0,
            ),
          );
      await _pumpPaymentHistory(
        tester,
        payments: [
          refunding('a', 'INR', 50000),
          refunding('b', 'USD', 1200),
          refunding('c', 'INR', 25000),
        ],
        events: {'event-1': buildEvent()},
      );
      expect(find.text(r'₹750 · $12 in refunds on their way'), findsOneWidget);
    });

    testWidgets('a sign-in that could not be read is asked for again', (
      tester,
    ) async {
      var reads = 0;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            uidProvider.overrideWith((ref) {
              reads += 1;
              return reads == 1
                  ? Stream<String?>.error(StateError('no sign-in'))
                  : Stream.value('runner-1');
            }),
            watchPaymentsForUserProvider(
              'runner-1',
            ).overrideWith((ref) => Stream.value(const <Payment>[])),
          ],
          child: _wrapPhoneSized(const PaymentHistoryScreen()),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Try again'));
      await pumpFeatureUi(tester);
      expect(reads, 2);
      expect(find.text('Try again'), findsNothing);
    });
  });
}

Future<void> _pumpPaymentSheet(WidgetTester tester) async {
  await pumpFeatureUi(tester);
}

Future<void> _pumpPaymentHistory(
  WidgetTester tester, {
  required List<Payment> payments,
  required Map<String, Event> events,
  Stream<List<Event>>? eventStream,
  ExternalUrlLauncher? launchUrl,
  bool settle = true,
}) async {
  final eventIds = {for (final payment in payments) payment.eventId};

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('runner-1')),
        if (launchUrl != null)
          externalUrlLauncherProvider.overrideWithValue(launchUrl),
        watchPaymentsForUserProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(payments)),
        if (eventIds.isNotEmpty)
          watchOwnEventCardsForEventsProvider.overrideWith(
            (ref, query) =>
                (eventStream ?? Stream.value(events.values.toList())).map(
                  (list) => {
                    for (final event in list) event.id: guestEventCardOf(event),
                  },
                ),
          ),
      ],
      child: _wrapPhoneSized(const PaymentHistoryScreen()),
    ),
  );
  if (settle) {
    await pumpFeatureUi(tester);
  } else {
    await tester.pump();
    await tester.pump();
  }
}

Payment _payment({
  required String id,
  required String orderId,
  required String eventId,
  required PaymentStatus status,
  required DateTime createdAt,
  String? paymentId,
  int amount = 25000,
  bool signUpFailed = false,
}) {
  return Payment(
    id: id,
    userId: 'runner-1',
    orderId: orderId,
    paymentId: paymentId ?? id,
    eventId: eventId,
    amount: amount,
    status: status,
    signUpFailed: signUpFailed,
    createdAt: createdAt,
  );
}
