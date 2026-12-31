import 'dart:async';
import 'dart:convert';

import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/data/razorpay_checkout.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

const _eventId = 'event-1';
final _farFuture = DateTime(2100).millisecondsSinceEpoch;

Map<String, Object?> _quote() => {
  'eventId': _eventId,
  'eventName': 'Sunday Run',
  'registrationRevision': 1,
  'startTimeMillis': 100,
  'amountPaise': 10000,
  'currency': 'INR',
  'cancellationPolicy': {
    'refundDeadlineMillis': 50,
    'eventStartsAtMillis': 100,
  },
};

const _khaltiPage = 'https://test-pay.khalti.com/?pidx=abc';

Map<String, Object?> _payment({
  String status = 'checkoutReady',
  bool checkout = true,
  int? refundQuote,
  int checkoutAmount = 10000,
  String currency = 'INR',
  Map<String, Object?>? nextAction,
}) => {
  'paymentId': 'pp_0123456789abcdef0123456789abcdef',
  'status': status,
  'amountPaise': 10000,
  'currency': currency,
  'mode': 'test',
  'refundedAmountPaise': 0,
  'expiresAtMillis': _farFuture,
  'checkout': checkout
      ? {
          'publicToken': 'rzp_test_oauth_organizer',
          'orderId': 'order_organizer1',
          'amountPaise': checkoutAmount,
          'currency': currency,
          'description': 'Sunday Run',
          'expiresAtMillis': _farFuture,
        }
      : null,
  'cancellationReason': null,
  'cancellationPolicy': {
    'refundDeadlineMillis': 50,
    'eventStartsAtMillis': 100,
  },
  'cancellationQuote': refundQuote == null
      ? null
      : {'refundAmountPaise': refundQuote},
  'nextAction': ?nextAction,
  'eventId': _eventId,
  'eventName': 'Sunday Run',
  'startTimeMillis': 100,
};

Map<String, Object?> _response({
  Map<String, Object?>? quote,
  Map<String, Object?>? payment,
  bool admitted = false,
}) => {
  'quote': quote,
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

/// The guest may have paid: the screen says so, and not to pay again.
final _mayHavePaid = isA<PaymentFailedException>().having(
  (error) => error.reason,
  'reason',
  PaymentFailureReason.unconfirmed,
);

void main() {
  late TestFirebaseFunctions functions;
  late FakeRazorpay razorpay;
  late PaymentRepository repository;
  late TestHttpsCallable checkout;
  late List<Map<Object?, Object?>> commands;
  late Map<String, Object? Function(Map<Object?, Object?>)> replies;
  late List<(Uri, LaunchMode)> launched;
  late Completer<void> backInApp;

  setUp(() {
    functions = TestFirebaseFunctions();
    razorpay = FakeRazorpay();
    launched = [];
    backInApp = Completer<void>();
    repository = PaymentRepository(
      functions,
      razorpayFactory: () => razorpay,
      externalUrlLauncher: (uri, {mode = LaunchMode.platformDefault}) async {
        launched.add((uri, mode));
        return true;
      },
      hostedPageReturn: () => backInApp.future,
      publicSiteUrl: Uri.parse('https://site.example/'),
      isWebOverride: false,
      targetPlatformOverride: TargetPlatform.android,
    );
    commands = [];
    replies = {};
    checkout = TestHttpsCallable('managePublicEventCheckout')
      ..onCall = (parameters) async {
        final command = parameters! as Map<Object?, Object?>;
        commands.add(command);
        return replies[command['action']]!(command);
      };
    functions.callables['managePublicEventCheckout'] = checkout;
  });

  Future<Object?> book([
    OrganizerPaymentMethod? method = OrganizerPaymentMethod.googlePay,
  ]) async {
    final session = await repository.prepareOrganizerCheckout(
      eventId: _eventId,
      displayName: ' Ada Guest ',
    );
    return repository.payOrganizerCheckout(
      session: session,
      method: method,
      displayName: 'Ada Guest',
      description: 'Sunday Run · Sun 1 Nov',
      userEmail: 'ada@example.com',
      userContact: '+919876543210',
    );
  }

  test(
    'a new booking pays the organizer account and admits on the server',
    () async {
      replies['find'] = (_) => _response();
      replies['quote'] = (_) => _response(quote: _quote());
      replies['prepare'] = (_) => _response(payment: _payment());
      replies['status'] = (_) => _response(
        payment: _payment(status: 'admitted', checkout: false, refundQuote: 0),
        admitted: true,
      );

      final future = book();
      await flushTestEventQueue();

      final prepare = commands.firstWhere((c) => c['action'] == 'prepare');
      expect(prepare['reviewedQuote'], _quote());
      expect(prepare['displayName'], 'Ada Guest');
      expect(prepare['inviteToken'], isNull);
      expect(prepare['requestId'], matches(RegExp(r'^[0-9a-f]{32}$')));
      final options = razorpay.openCalls.single;
      expect(options['key'], 'rzp_test_oauth_organizer');
      expect((options['prefill'] as Map)['method'], 'upi');
      expect(
        options['config'],
        OrganizerPaymentMethod.googlePay.razorpayDisplayConfig(),
      );
      expect(options['order_id'], 'order_organizer1');
      expect(options['amount'], 10000);

      razorpay.emitSuccess(
        const RazorpaySuccessResponse(
          paymentId: 'pay_1',
          orderId: 'order_organizer1',
          signature: 'signature',
        ),
      );
      final result = await future;

      final status = commands.last;
      expect(status['action'], 'status');
      expect(status['callback'], {
        'paymentId': 'pay_1',
        'signature': 'signature',
      });
      expect(
        (result! as dynamic).paymentId,
        'pp_0123456789abcdef0123456789abcdef',
      );
      expect((result as dynamic).orderId, 'order_organizer1');
      expect(functions.callables.containsKey('createRazorpayOrder'), isFalse);
      expect(razorpay.cleared, isTrue);
    },
  );

  test('an existing admission completes without opening checkout', () async {
    replies['find'] = (_) => _response(
      payment: _payment(status: 'admitted', checkout: false),
      admitted: true,
    );
    final result = await book();
    expect((result! as dynamic).amountInPaise, 10000);
    expect(razorpay.openCalls, isEmpty);
    expect(commands.map((c) => c['action']), ['find']);
  });

  test('an open checkout resumes without a new quote', () async {
    replies['find'] = (_) => _response(payment: _payment());
    final future = book();
    await flushTestEventQueue();
    expect(commands.map((c) => c['action']), ['find']);
    expect(razorpay.openCalls.single['order_id'], 'order_organizer1');
    razorpay.emitError(const RazorpayFailureResponse(isCancelled: true));
    await expectLater(future, throwsA(isA<PaymentCancelledException>()));
  });

  test(
    'a callback for another order is ignored; a malformed one fails',
    () async {
      replies['find'] = (_) => _response(payment: _payment());
      final future = book();
      await flushTestEventQueue();
      razorpay.emitSuccess(
        const RazorpaySuccessResponse(
          paymentId: 'pay_other',
          orderId: 'order_other',
          signature: 'sig',
        ),
      );
      await flushTestEventQueue();
      expect(commands.where((c) => c['action'] == 'status'), isEmpty);
      razorpay.emitSuccess(
        const RazorpaySuccessResponse(
          paymentId: 'pay_1',
          orderId: 'order_organizer1',
          signature: null,
        ),
      );
      await expectLater(
        future,
        throwsA(isA<PaymentVerificationFailedException>()),
      );
    },
  );

  test('a failed verification is not reported as booked', () async {
    replies['find'] = (_) => _response(payment: _payment());
    replies['status'] = (_) =>
        _response(payment: _payment(status: 'failed', checkout: false));
    final future = book();
    await flushTestEventQueue();
    razorpay.emitSuccess(
      const RazorpaySuccessResponse(
        paymentId: 'pay_1',
        orderId: 'order_organizer1',
        signature: 'sig',
      ),
    );
    await expectLater(future, throwsA(_mayHavePaid));
  });

  test(
    'a guest who paid is never told it failed when checking fails',
    () async {
      replies['find'] = (_) => _response(payment: _payment());
      replies['status'] = (_) => throw TestFirebaseFunctionsException(
        code: 'unavailable',
        message: 'The connection was lost.',
      );
      final future = book();
      await flushTestEventQueue();
      razorpay.emitSuccess(
        const RazorpaySuccessResponse(
          paymentId: 'pay_1',
          orderId: 'order_organizer1',
          signature: 'sig',
        ),
      );
      await expectLater(future, throwsA(_mayHavePaid));
    },
  );

  test(
    'a checkout whose amount disagrees with its payment is rejected',
    () async {
      replies['find'] = (_) => _response(payment: _payment(checkoutAmount: 1));
      await expectLater(
        book(),
        throwsA(isA<PaymentVerificationFailedException>()),
      );
      expect(razorpay.openCalls, isEmpty);
    },
  );

  test('cancellation confirms the server-quoted organizer refund', () async {
    replies['status'] = (_) => _response(
      payment: _payment(status: 'admitted', checkout: false, refundQuote: 0),
      admitted: true,
    );
    replies['cancelAdmission'] = (_) =>
        _response(payment: _payment(status: 'cancelled', checkout: false));
    await repository.cancelOrganizerBooking(
      eventId: _eventId,
      paymentId: 'pp_0123456789abcdef0123456789abcdef',
    );
    expect(commands.last, {
      'action': 'cancelAdmission',
      'paymentId': 'pp_0123456789abcdef0123456789abcdef',
      'expectedRefundAmountPaise': 0,
    });
  });

  test('cancellation is refused once the server offers no quote', () async {
    replies['status'] = (_) => _response(
      payment: _payment(status: 'admitted', checkout: false),
      admitted: true,
    );
    await expectLater(
      repository.cancelOrganizerBooking(
        eventId: _eventId,
        paymentId: 'pp_0123456789abcdef0123456789abcdef',
      ),
      throwsA(isA<PaymentFailedException>()),
    );
    expect(commands.map((c) => c['action']), ['status']);
  });

  test('each payment-page choice narrows Razorpay to that method', () {
    Map<Object?, Object?> instrument(OrganizerPaymentMethod method) {
      final display = method.razorpayDisplayConfig()['display']! as Map;
      final blocks = display['blocks']! as Map;
      final block = blocks['catch']! as Map;
      expect(display['sequence'], ['block.catch']);
      expect(display['preferences'], {'show_default_blocks': false});
      return (block['instruments']! as List).single as Map;
    }

    expect(instrument(OrganizerPaymentMethod.googlePay), {
      'method': 'upi',
      'flows': ['intent'],
      'apps': ['google_pay'],
    });
    expect(instrument(OrganizerPaymentMethod.phonePe)['apps'], ['phonepe']);
    expect(instrument(OrganizerPaymentMethod.paytm)['apps'], ['paytm']);
    expect(instrument(OrganizerPaymentMethod.otherUpi), {'method': 'upi'});
    expect(instrument(OrganizerPaymentMethod.card), {'method': 'card'});
    expect(instrument(OrganizerPaymentMethod.netbanking), {
      'method': 'netbanking',
    });
  });

  test(
    'prepare carries the frozen refund deadline to the payment page',
    () async {
      replies['find'] = (_) => _response(payment: _payment());
      final session = await repository.prepareOrganizerCheckout(
        eventId: _eventId,
        displayName: 'Ada',
      );
      expect(session.admitted, isFalse);
      expect(session.payment.refundDeadlineMillis, 50);
      expect(razorpay.openCalls, isEmpty);
    },
  );

  test('only organizer ledger ids mark an organizer booking', () {
    expect(isOrganizerPaymentId('pp_abc'), isTrue);
    expect(isOrganizerPaymentId('pay_native'), isFalse);
    expect(isOrganizerPaymentId(null), isFalse);
  });

  group('nextAction', () {
    PaymentNextAction? parse(Object? value, {bool hasCheckout = false}) =>
        PaymentNextAction.tryParse(value, hasCheckout: hasCheckout);

    test('Razorpay needs a checkout block; hosted pages need none', () {
      final razorpay = {'type': 'sdkCheckout', 'provider': 'razorpay'};
      expect(
        parse(razorpay, hasCheckout: true),
        const SdkCheckoutAction(SdkCheckoutAction.razorpay),
      );
      expect(parse(razorpay), isNull);
      final khalti = {'type': 'redirect', 'url': _khaltiPage};
      expect(parse(khalti), isA<RedirectPaymentAction>());
      expect(parse(khalti, hasCheckout: true), isNull);
      expect((parse(khalti)! as RedirectPaymentAction).provider, 'khalti');
    });

    test('only the provider hosts are followed', () {
      for (final url in [
        'https://pay.khalti.com.evil.test/',
        'http://pay.khalti.com/',
        'https://example.com/',
        'https://epay.esewa.com.np',
      ]) {
        expect(parse({'type': 'redirect', 'url': url}), isNull, reason: url);
      }
      expect(
        parse({'type': 'redirect', 'url': _khaltiPage, 'extra': 1}),
        isNull,
      );
      expect(parse({'type': 'connectAccount'}), isNull);
    });

    test('a form post keeps its fields and rejects bad names', () {
      final form = parse({
        'type': 'formPost',
        'url': 'https://rc-epay.esewa.com.np/api/epay/main/v2/form',
        'fields': {'amount': '100', 'signature': 'sig'},
      });
      expect(form, isA<FormPostPaymentAction>());
      expect((form! as FormPostPaymentAction).fields, {
        'amount': '100',
        'signature': 'sig',
      });
      expect((form as FormPostPaymentAction).provider, 'esewa');
      expect(
        parse({
          'type': 'formPost',
          'url': 'https://rc-epay.esewa.com.np/form',
          'fields': {'1bad': 'x'},
        }),
        isNull,
      );
      expect(
        parse({
          'type': 'formPost',
          'url': 'https://rc-epay.esewa.com.np/form',
          'fields': {'amount': 100},
        }),
        isNull,
      );
    });
  });

  test('a quote above the price shown stops before anything is held', () async {
    replies['find'] = (_) => _response();
    replies['quote'] = (_) => _response(quote: _quote());
    replies['prepare'] = (_) => _response(payment: _payment());
    Future<OrganizerCheckoutSession> prepare(int shown) =>
        repository.prepareOrganizerCheckout(
          eventId: _eventId,
          displayName: 'Ada Guest',
          shownAmountPaise: shown,
        );

    await expectLater(
      prepare(9000),
      throwsA(
        isA<EventPriceRoseException>().having(
          (error) => error.amountInPaise,
          'amountInPaise',
          10000,
        ),
      ),
    );
    expect(commands.map((c) => c['action']), ['find', 'quote']);

    // The guest agrees to the new price; a price that came down is theirs.
    expect((await prepare(10000)).payment.amountPaise, 10000);
    expect((await prepare(12000)).payment.amountPaise, 10000);
  });

  test('a payment in another currency is accepted as the server sent it', () {
    replies['find'] = (_) => _response();
    replies['quote'] = (_) =>
        _response(quote: {..._quote(), 'currency': 'NPR'});
    replies['prepare'] = (_) => _response(
      payment: _payment(
        currency: 'NPR',
        checkout: false,
        nextAction: {'type': 'redirect', 'url': _khaltiPage},
      ),
    );
    expect(
      repository.prepareOrganizerCheckout(eventId: _eventId, displayName: 'A'),
      completion(
        isA<OrganizerCheckoutSession>().having(
          (session) => session.payment.currency,
          'currency',
          'NPR',
        ),
      ),
    );
  });

  test('a page off the provider hosts is never opened', () async {
    replies['find'] = (_) => _response(
      payment: _payment(
        checkout: false,
        nextAction: {'type': 'redirect', 'url': 'https://example.com/pay'},
      ),
    );
    await expectLater(
      book(null),
      throwsA(isA<PaymentVerificationFailedException>()),
    );
    expect(launched, isEmpty);
  });

  test(
    'a hosted page opens in the browser and admits only on the server',
    () async {
      replies['find'] = (_) => _response(
        payment: _payment(
          checkout: false,
          nextAction: {'type': 'redirect', 'url': _khaltiPage},
        ),
      );
      replies['status'] = (_) => _response(
        payment: _payment(status: 'admitted', checkout: false, refundQuote: 0),
        admitted: true,
      );
      final future = book(null);
      await flushTestEventQueue();
      expect(launched.single, (
        Uri.parse(_khaltiPage),
        LaunchMode.externalApplication,
      ));
      expect(razorpay.openCalls, isEmpty);
      // Nothing is asked of the server until the guest comes back.
      expect(commands.map((c) => c['action']), ['find']);

      backInApp.complete();
      final result = await future;
      expect(commands.last, {
        'action': 'status',
        'paymentId': 'pp_0123456789abcdef0123456789abcdef',
        'callback': null,
      });
      expect((result! as dynamic).provider, 'khalti');
      expect((result as dynamic).amountInPaise, 10000);
    },
  );

  test('coming back without paying leaves the payment open', () async {
    final page = _payment(
      checkout: false,
      nextAction: {'type': 'redirect', 'url': _khaltiPage},
    );
    replies['find'] = (_) => _response(payment: page);
    replies['status'] = (_) => _response(payment: page);
    final future = book(null);
    await flushTestEventQueue();
    backInApp.complete();
    await expectLater(future, throwsA(isA<PaymentCancelledException>()));
  });

  test('a form post opens the website page that posts it', () async {
    const fields = {'amount': '100', 'signature': 'sig'};
    const url = 'https://rc-epay.esewa.com.np/api/epay/main/v2/form';
    replies['find'] = (_) => _response(
      payment: _payment(
        checkout: false,
        nextAction: {'type': 'formPost', 'url': url, 'fields': fields},
      ),
    );
    unawaited(book(null).catchError((_) => null));
    await flushTestEventQueue();
    final (opened, mode) = launched.single;
    expect(mode, LaunchMode.externalApplication);
    expect(
      opened.replace(fragment: ''),
      Uri.parse('https://site.example/pay/continue#'),
    );
    expect(opened.query, isEmpty);
    final padded = opened.fragment.padRight(
      (opened.fragment.length + 3) ~/ 4 * 4,
      '=',
    );
    expect(jsonDecode(utf8.decode(base64Url.decode(padded))), {
      'type': 'formPost',
      'url': url,
      'fields': fields,
    });
    repository.dispose();
  });
}
