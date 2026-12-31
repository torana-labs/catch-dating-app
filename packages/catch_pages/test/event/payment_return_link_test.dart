import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_pages/event/organizer_event_checkout_controller.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

// A provider's hosted page returns a guest who paid in the app to
// `/app/booking/<eventId>?payment=<paymentId>`; the app rebuilds the payment
// from that id alone (#2955). Only the app's own checkouts ask for that
// address, so the website's `/booking/` links never open the app.

const _eventId = 'event-1';
const _paymentId = 'pp_0123456789abcdef0123456789abcdef';
const _khaltiPage = 'https://test-pay.khalti.com/?pidx=abc';
final _farFuture = DateTime(2100).millisecondsSinceEpoch;

Map<String, Object?> _payment({
  String status = 'checkoutReady',
  String paymentId = _paymentId,
  String eventId = _eventId,
  bool hostedPage = true,
  String? provider,
}) => {
  'paymentId': paymentId,
  'status': status,
  'amountPaise': 10000,
  'currency': 'NPR',
  'mode': 'test',
  'provider': ?provider,
  'refundedAmountPaise': 0,
  'expiresAtMillis': _farFuture,
  'checkout': null,
  'cancellationReason': null,
  'cancellationPolicy': null,
  'cancellationQuote': null,
  if (hostedPage && const {'checkoutReady', 'failed'}.contains(status))
    'nextAction': {'type': 'redirect', 'url': _khaltiPage},
  'eventId': eventId,
  'eventName': 'Sunday Run',
  'startTimeMillis': 100,
};

Map<String, Object?> _response({
  Map<String, Object?>? payment,
  bool admitted = false,
}) => {
  'quote': null,
  'payment': payment,
  'admission': admitted
      ? {
          'eventId': _eventId,
          'attendeeId': 'attendee-1',
          'status': 'registered',
        }
      : null,
  'serverTimeMillis': 1,
};

void main() {
  late TestFirebaseFunctions functions;
  late PaymentRepository repository;
  late List<Map<Object?, Object?>> statusReads;
  late Object? Function(Map<Object?, Object?>) reply;
  late Completer<void> backInApp;

  setUp(() {
    functions = TestFirebaseFunctions();
    backInApp = Completer<void>();
    statusReads = [];
    reply = (_) => _response(payment: _payment());
    repository = PaymentRepository(
      functions,
      razorpayFactory: FakeRazorpay.new,
      externalUrlLauncher: (uri, {mode = LaunchMode.platformDefault}) async =>
          true,
      hostedPageReturn: () => backInApp.future,
      publicSiteUrl: Uri.parse('https://site.example/'),
      isWebOverride: false,
      targetPlatformOverride: TargetPlatform.android,
    );
    functions.callables['managePublicEventCheckout'] =
        TestHttpsCallable('managePublicEventCheckout')
          ..onCall = (parameters) async {
            final command = parameters! as Map<Object?, Object?>;
            if (command['action'] == 'status') statusReads.add(command);
            return reply(command);
          };
  });
  tearDown(() => repository.dispose());

  Future<PaymentConfirmationData> openLink([String paymentId = _paymentId]) =>
      repository.organizerPaymentReturn(
        eventId: _eventId,
        paymentId: paymentId,
      );

  group('the return link', () {
    test('is the app booking route, and carries our payment id', () {
      expect(Routes.paymentReturnScreen.path, '/app/booking/:eventId');
      expect(Routes.paymentReturnScreen.audience, AppRouteAudience.consumer);
      for (final link in [
        '/app/booking/$_eventId?payment=$_paymentId',
        '/app/booking/$_eventId/?payment=$_paymentId',
        'https://site.example/app/booking/$_eventId?payment=$_paymentId',
      ]) {
        expect(paymentIdFromReturnLink(Uri.parse(link)), _paymentId);
      }
      // A missing or malformed id is kept, so the screen says the link is
      // not valid.
      expect(paymentIdFromReturnLink(Uri.parse('/app/booking/$_eventId')), '');
      expect(
        paymentIdFromReturnLink(Uri.parse('/app/booking/$_eventId?payment=')),
        '',
      );
      expect(
        paymentIdFromReturnLink(
          Uri.parse('/app/booking/$_eventId?payment=pay_1'),
        ),
        'pay_1',
      );
      expect(isOrganizerPaymentLinkId(_paymentId), isTrue);
      for (final id in ['pay_1', 'pp_123', 'pp_${'G' * 32}', '']) {
        expect(isOrganizerPaymentLinkId(id), isFalse, reason: id);
      }
    });

    for (final location in [
      '/app/booking/$_eventId?payment=$_paymentId',
      '/app/booking/$_eventId/?payment=$_paymentId',
    ]) {
      testWidgets('matches $location', (tester) async {
        final opened = <(String, String)>[];
        final router = GoRouter(
          initialLocation: location,
          errorBuilder: (context, state) => throw StateError(location),
          routes: [
            GoRoute(
              path: Routes.paymentReturnScreen.path,
              name: Routes.paymentReturnScreen.name,
              builder: (context, state) {
                opened.add((
                  state.pathParameters['eventId']!,
                  paymentIdFromReturnLink(state.uri),
                ));
                return const SizedBox.shrink();
              },
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          WidgetsApp.router(
            routerConfig: router,
            color: const Color(0xFF000000),
          ),
        );
        await pumpFeatureUi(tester);
        expect(opened.toSet(), {(_eventId, _paymentId)});
      });
    }

    test('a website booking link is not the app route', () {
      final route = GoRoute(
        path: Routes.paymentReturnScreen.path,
        builder: (context, state) => const SizedBox.shrink(),
      );
      for (final location in [
        '/booking/$_eventId',
        '/booking/$_eventId?payment=$_paymentId',
      ]) {
        expect(route.matchPatternAsPrefix(location), isNull, reason: location);
      }
    });

    test(
      'the app asks the server for it when it prepares a checkout',
      () async {
        final commands = <Map<Object?, Object?>>[];
        reply = (command) {
          commands.add(command);
          return switch (command['action']) {
            'quote' => {
              ..._response(),
              'quote': {
                'eventId': _eventId,
                'eventName': 'Sunday Run',
                'registrationRevision': 1,
                'startTimeMillis': 100,
                'amountPaise': 10000,
                'currency': 'NPR',
                'cancellationPolicy': {
                  'refundDeadlineMillis': 50,
                  'eventStartsAtMillis': 100,
                },
              },
            },
            'prepare' => _response(payment: _payment()),
            _ => _response(),
          };
        };
        await repository.prepareOrganizerCheckout(
          eventId: _eventId,
          displayName: 'Ada Guest',
        );
        final prepare = commands.singleWhere((c) => c['action'] == 'prepare');
        expect(prepare['returnSurface'], 'app');
        // Only prepare names a surface; the other actions keep their payloads.
        for (final command in commands.where((c) => c != prepare)) {
          expect(command.containsKey('returnSurface'), isFalse);
        }
      },
    );
  });

  group('a cold open keeps the link through sign-in', () {
    const link = '/app/booking/$_eventId?payment=$_paymentId';
    String? redirect(AsyncValue<String?> uid, AsyncValue<UserProfile?> user) =>
        appRedirect(
          uidAsync: uid,
          userProfileAsync: user,
          hasPendingAuthVerification: false,
          matchedLocation: '/app/booking/$_eventId',
          uri: Uri.parse(link),
        );

    test('while auth loads, and when signed out', () {
      final loading = Uri.parse(
        redirect(const AsyncLoading(), const AsyncLoading())!,
      );
      expect(loading.path, Routes.loadingScreen.path);
      expect(loading.queryParameters[routeFromQueryParam], link);
      final signedOut = Uri.parse(
        redirect(const AsyncData(null), const AsyncData(null))!,
      );
      expect(signedOut.path, Routes.startScreen.path);
      expect(signedOut.queryParameters[routeFromQueryParam], link);
    });

    test('and opens it for a signed-in guest', () {
      expect(
        redirect(
          const AsyncData('runner-1'),
          AsyncData(buildSocialReadyUser()),
        ),
        isNull,
      );
    });
  });

  group('a cold open rebuilds the payment from its id', () {
    test('an admitted payment shows the ticket', () async {
      reply = (_) => _response(
        payment: _payment(status: 'admitted', hostedPage: false),
        admitted: true,
      );
      final data = await openLink();
      expect(statusReads.single, {
        'action': 'status',
        'paymentId': _paymentId,
        'callback': null,
      });
      expect(data.status, PaymentStatus.completed);
      expect(data.paymentId, _paymentId);
      expect(data.eventId, _eventId);
      expect(data.amountInPaise, 10000);
      expect(data.currency, 'NPR');
    });

    test('a checkout still open is pending, named for its provider', () async {
      final data = await openLink();
      expect(statusReads, hasLength(1));
      expect(data.status, PaymentStatus.pending);
      expect(data.provider, 'khalti');
    });

    test('a payment with no page left still names its provider', () async {
      for (final (provider, expected) in [
        ('esewa', 'esewa'),
        // An older server does not say, and the app does not guess.
        (null, ''),
      ]) {
        reply = (_) => _response(
          payment: _payment(status: 'expired', provider: provider),
        );
        expect((await openLink()).provider, expected);
      }
    });

    testWidgets('a confirming payment is read again until it admits', (
      tester,
    ) async {
      var reads = 0;
      reply = (_) => ++reads < 3
          ? _response(payment: _payment(status: 'captured'))
          : _response(
              payment: _payment(status: 'admitted', hostedPage: false),
              admitted: true,
            );
      PaymentConfirmationData? data;
      unawaited(openLink().then((value) => data = value));
      for (var i = 0; i < 3; i++) {
        await pumpFeatureUiFor(tester, const Duration(seconds: 2));
      }
      expect(reads, 3);
      expect(data?.status, PaymentStatus.completed);
    });

    testWidgets('a payment still confirming after the reads stays pending', (
      tester,
    ) async {
      reply = (_) => _response(payment: _payment(status: 'verifying'));
      PaymentConfirmationData? data;
      unawaited(openLink().then((value) => data = value));
      for (var i = 0; i < 6; i++) {
        await pumpFeatureUiFor(tester, const Duration(seconds: 2));
      }
      expect(statusReads, hasLength(6));
      expect(data?.status, PaymentStatus.pending);
    });

    for (final (status, expected) in [
      ('failed', PaymentStatus.failed),
      ('expired', PaymentStatus.failed),
      ('reviewRequired', PaymentStatus.failed),
      ('refunded', PaymentStatus.refunded),
      ('cancelled', PaymentStatus.refunded),
    ]) {
      test('a $status payment shows the event with what went wrong', () async {
        reply = (_) => _response(payment: _payment(status: status));
        final data = await openLink();
        expect(data.status, expected);
        expect(data.eventId, _eventId);
      });
    }
  });

  group('a link that is not the guest’s own payment shows an error', () {
    test('the server refuses another guest’s payment', () async {
      functions.callables['managePublicEventCheckout']!.error =
          TestFirebaseFunctionsException(
            code: 'permission-denied',
            message: 'Payment unavailable.',
          );
      await expectLater(
        openLink(),
        throwsA(
          isA<PaymentFailedException>().having(
            (e) => e.message,
            'message',
            contains('Payment unavailable.'),
          ),
        ),
      );
    });

    test('an unknown payment is not shown as anything', () async {
      reply = (_) => _response();
      await expectLater(openLink(), throwsA(isA<PaymentFailedException>()));
    });

    test('a payment for another event is refused', () async {
      reply = (_) => _response(payment: _payment(eventId: 'event-2'));
      await expectLater(
        openLink(),
        throwsA(isA<PaymentVerificationFailedException>()),
      );
    });

    test('a payment the response does not name is refused', () async {
      reply = (_) => _response(payment: _payment(paymentId: 'pp_${'f' * 32}'));
      await expectLater(
        openLink(),
        throwsA(isA<PaymentVerificationFailedException>()),
      );
    });

    test('a malformed id never reaches the server', () async {
      await expectLater(
        openLink('pay_1'),
        throwsA(isA<PaymentFailedException>()),
      );
      expect(statusReads, isEmpty);
    });
  });

  group('with the app’s own attempt still running', () {
    Future<PaymentConfirmationData> payHostedPage() async {
      final session = OrganizerCheckoutSession(
        eventId: _eventId,
        admitted: false,
        payment: OrganizerCheckoutPayment(
          paymentId: _paymentId,
          status: 'checkoutReady',
          amountPaise: 10000,
          currency: 'NPR',
          nextAction: RedirectPaymentAction(Uri.parse(_khaltiPage)),
        ),
      );
      return repository.payOrganizerCheckout(
        session: session,
        method: null,
        displayName: 'Ada Guest',
        description: 'Sunday Run',
        userEmail: 'ada@example.com',
        userContact: '+9779800000000',
      );
    }

    test('the link waits for the attempt instead of asking twice', () async {
      reply = (_) => _response(
        payment: _payment(status: 'admitted', hostedPage: false),
        admitted: true,
      );
      final attempt = payHostedPage();
      await flushTestEventQueue();
      final link = openLink();
      await flushTestEventQueue();
      expect(statusReads, isEmpty);
      expect(repository.isShownByReturnLink(_paymentId), isTrue);

      backInApp.complete();
      final fromLink = await link;
      final fromAttempt = await attempt;
      expect(statusReads, hasLength(1));
      expect(fromLink.status, PaymentStatus.completed);
      expect(fromLink.provider, 'khalti');
      expect(fromAttempt.paymentId, fromLink.paymentId);
    });

    test(
      'an attempt that ends unpaid leaves the link the server’s answer',
      () async {
        final attempt = payHostedPage();
        await flushTestEventQueue();
        final link = openLink();
        await flushTestEventQueue();

        backInApp.complete();
        await expectLater(attempt, throwsA(isA<PaymentCancelledException>()));
        final fromLink = await link;
        // The attempt read once, then the link read the current status.
        expect(statusReads, hasLength(2));
        expect(fromLink.status, PaymentStatus.pending);
        expect(fromLink.provider, 'khalti');
      },
    );

    test('a link for another payment does not take the attempt over', () async {
      final other = 'pp_${'a' * 32}';
      reply = (command) => _response(
        payment: _payment(paymentId: command['paymentId']! as String),
      );
      final attempt = payHostedPage();
      await flushTestEventQueue();
      await openLink(other);
      expect(statusReads.single['paymentId'], other);
      expect(repository.isShownByReturnLink(_paymentId), isFalse);
      repository.dispose();
      await expectLater(attempt, throwsA(isA<SignInRequiredException>()));
    });

    test('a new attempt for the payment is the caller’s again', () async {
      reply = (_) => _response(payment: _payment());
      final first = payHostedPage();
      await flushTestEventQueue();
      final link = openLink();
      await flushTestEventQueue();
      backInApp.complete();
      await expectLater(first, throwsA(isA<PaymentCancelledException>()));
      await link;
      expect(repository.isShownByReturnLink(_paymentId), isTrue);

      backInApp = Completer<void>();
      final second = payHostedPage();
      await flushTestEventQueue();
      expect(repository.isShownByReturnLink(_paymentId), isFalse);
      backInApp.complete();
      await expectLater(second, throwsA(isA<PaymentCancelledException>()));
    });

    test('the booking dock neither navigates nor errors once the link '
        'shows the outcome', () async {
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData('runner-1')),
          paymentRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      container.listen(organizerEventCheckoutControllerProvider, (_, _) {});
      final checkout = container.read(
        organizerEventCheckoutControllerProvider.notifier,
      );
      Future<PaymentConfirmationData?> pay() => checkout.pay(
        event: buildEvent(),
        user: buildSocialReadyUser(),
        session: OrganizerCheckoutSession(
          eventId: _eventId,
          admitted: false,
          payment: OrganizerCheckoutPayment(
            paymentId: _paymentId,
            status: 'checkoutReady',
            amountPaise: 10000,
            currency: 'NPR',
            nextAction: RedirectPaymentAction(Uri.parse(_khaltiPage)),
          ),
        ),
        method: null,
      );

      // Paid: the link shows the ticket, so the dock does not push another.
      reply = (_) => _response(
        payment: _payment(status: 'admitted', hostedPage: false),
        admitted: true,
      );
      final paid = pay();
      await flushTestEventQueue();
      final link = openLink();
      backInApp.complete();
      expect(await paid, isNull);
      expect((await link).status, PaymentStatus.completed);

      // Unpaid: the link shows why, so the dock shows no error of its own.
      reply = (_) => _response(payment: _payment());
      backInApp = Completer<void>();
      final unpaid = pay();
      await flushTestEventQueue();
      final secondLink = repository.organizerPaymentReturn(
        eventId: _eventId,
        paymentId: _paymentId,
      );
      backInApp.complete();
      expect(await unpaid, isNull);
      expect((await secondLink).status, PaymentStatus.pending);

      // Without a link, the dock still gets its receipt.
      reply = (_) => _response(
        payment: _payment(status: 'admitted', hostedPage: false),
        admitted: true,
      );
      backInApp = Completer<void>();
      final alone = pay();
      await flushTestEventQueue();
      backInApp.complete();
      expect((await alone)?.paymentId, _paymentId);
    });
  });
}
