part of 'payment_repository.dart';

/// Organizer-routed paid bookings. Kept beside [PaymentRepository] so it
/// shares the attempt lease, deadline and session-ownership checks.
extension OrganizerPaymentCheckout on PaymentRepository {
  /// Resumes or prepares the guest's organizer-routed payment. The server
  /// quote fixes the amount and refund deadline the payment page shows; the
  /// payment belongs to the organizer's own provider account, and its
  /// `nextAction` says how the app pays it.
  Future<OrganizerCheckoutSession> prepareOrganizerCheckout({
    required String eventId,
    required String displayName,
  }) async {
    if (!supportsPaidBookings) {
      throw const PaidBookingUnsupportedException();
    }
    _requireCurrentSession();
    // The UID-owned ledger survives app restarts: resume it before quoting.
    var response = await _organizerCheckout({
      'action': 'find',
      'eventId': eventId,
    }, eventId: eventId);
    var payment = response.payment;
    if (!response.admitted && (payment == null || payment.isClosed)) {
      _requireCurrentSession();
      final quoted = await _organizerCheckout({
        'action': 'quote',
        'eventId': eventId,
      }, eventId: eventId);
      final quote = quoted.quote;
      if (quote == null) {
        throw const PaidBookingUnavailableException(
          PaidBookingUnavailableReason.notOfferedInApp,
        );
      }
      _requireCurrentSession();
      response = await _organizerCheckout({
        'action': 'prepare',
        'eventId': eventId,
        'requestId': _newOrganizerRequestId(),
        'displayName': displayName.trim(),
        'reviewedQuote': quote,
        'inviteToken': null,
        // A hosted page returns the guest to /app/booking/..., the one
        // address that opens the app; the website keeps /booking/.
        'returnSurface': 'app',
      }, eventId: eventId);
      payment = response.payment;
    }
    _requireCurrentSession();
    if (payment == null) {
      throw const PaymentFailedException(
        'Your payment is being checked. Open the event again in a moment.',
        reason: PaymentFailureReason.unconfirmed,
      );
    }
    if (!response.admitted && payment.nextAction == null) {
      throw const PaymentFailedException(
        'Your payment is being checked. Open the event again in a moment.',
        reason: PaymentFailureReason.unconfirmed,
      );
    }
    return OrganizerCheckoutSession(
      eventId: eventId,
      payment: payment,
      admitted: response.admitted,
    );
  }

  /// Confirmation for a session the server already admitted.
  PaymentConfirmationData organizerConfirmation(
    OrganizerCheckoutSession session,
  ) => PaymentConfirmationData(
    paymentId: session.payment.paymentId,
    orderId: session.payment.checkout?.orderId ?? session.payment.paymentId,
    amountInPaise: session.payment.amountPaise,
    currency: session.payment.currency,
    eventId: session.eventId,
    provider: session.payment.provider ?? '',
  );

  /// Follows the payment's `nextAction`: Razorpay's secure checkout for the
  /// [method] the guest chose on Catch's payment page, or the provider's own
  /// hosted page, where the guest chooses there. Either way only the server
  /// ledger admits.
  Future<PaymentConfirmationData> payOrganizerCheckout({
    required OrganizerCheckoutSession session,
    required OrganizerPaymentMethod? method,
    required String displayName,
    required String description,
    required String userEmail,
    required String userContact,
  }) async {
    if (session.admitted) return organizerConfirmation(session);
    if (!supportsPaidBookings) {
      throw const PaidBookingUnsupportedException();
    }
    _requireCurrentSession();
    if (_activeAttempt != null) {
      throw const PaymentFailedException(
        'Another payment is already in progress.',
        reason: PaymentFailureReason.inProgress,
      );
    }
    final payment = session.payment;
    final action = payment.nextAction;
    if (action == null) {
      throw const PaymentFailedException(
        'Your payment is being checked. Open the event again in a moment.',
        reason: PaymentFailureReason.unconfirmed,
      );
    }
    // An SDK this app has no checkout for takes the unsupported path before
    // any attempt starts.
    if (action is SdkCheckoutAction && !_checkouts.supports(action.provider)) {
      throw const PaidBookingUnsupportedException();
    }
    final attempt = _PaymentAttempt(
      session.eventId,
      paymentId: payment.paymentId,
      provider: action.provider,
    );
    _returnLinkPayments.remove(payment.paymentId);
    _activeAttempt = attempt;
    unawaited(switch (action) {
      final SdkCheckoutAction sdk => _openOrganizerCheckout(
        attempt,
        payment,
        sdk,
        method: method,
        displayName: displayName,
        description: description,
        userEmail: userEmail,
        userContact: userContact,
      ),
      final HostedPaymentPageAction page => _openHostedOrganizerPage(
        attempt,
        payment,
        page,
      ),
    });
    return attempt.result.future;
  }

  /// Cancels an organizer-routed booking at the refund the server quotes now.
  Future<void> cancelOrganizerBooking({
    required String eventId,
    required String paymentId,
  }) async {
    _requireCurrentSession();
    final current = await _organizerCheckout(
      {'action': 'status', 'paymentId': paymentId, 'callback': null},
      eventId: eventId,
      paymentId: paymentId,
      paying: false,
    );
    final refund = current.payment?.refundQuotePaise;
    if (refund == null) {
      throw const PaymentFailedException(
        'This booking can no longer be canceled.',
        reason: PaymentFailureReason.cancellationClosed,
      );
    }
    _requireCurrentSession();
    await _organizerCheckout(
      {
        'action': 'cancelAdmission',
        'paymentId': paymentId,
        'expectedRefundAmountPaise': refund,
      },
      eventId: eventId,
      paymentId: paymentId,
      paying: false,
    );
  }

  Future<void> _openOrganizerCheckout(
    _PaymentAttempt attempt,
    OrganizerCheckoutPayment payment,
    SdkCheckoutAction action, {
    required OrganizerPaymentMethod? method,
    required String displayName,
    required String description,
    required String userEmail,
    required String userContact,
  }) async {
    try {
      _checkouts.open(
        action,
        razorpay: (checkout) => _openOrganizerRazorpay(
          attempt,
          payment,
          checkout,
          method: method,
          displayName: displayName,
          description: description,
          userEmail: userEmail,
          userContact: userContact,
        ),
      );
    } catch (error, stackTrace) {
      // The caller awaits the attempt result, not this unawaited task;
      // _failAttempt forwards the normalized error and stack to that result.
      _failAttempt(
        attempt,
        _normalizePaymentError(
          error,
          stackTrace: stackTrace,
          fallbackMessage: 'Unable to launch the payment checkout.',
        ),
        stackTrace,
      );
    }
  }

  /// Opens Razorpay's checkout on the [method] the guest chose.
  void _openOrganizerRazorpay(
    _PaymentAttempt attempt,
    OrganizerCheckoutPayment payment,
    RazorpayCheckout checkout, {
    required OrganizerPaymentMethod? method,
    required String displayName,
    required String description,
    required String userEmail,
    required String userContact,
  }) {
    attempt.checkout = checkout;
    final order = payment.checkout!;
    if (order.expiresAtMillis <= DateTime.now().millisecondsSinceEpoch) {
      throw const PaymentFailedException(
        'This checkout has expired. Please try again.',
      );
    }
    checkout.configure(
      onSuccess: (result) =>
          _onOrganizerSuccess(attempt, payment, order, result),
      onFailure: (result) => _onError(attempt, result),
    );
    if (!_ownsAttempt(attempt)) return;
    attempt.deadline = Timer(const Duration(minutes: 10), () {
      _failAttempt(
        attempt,
        const PaymentFailedException(
          'The payment took too long. Please check its status before retrying.',
          reason: PaymentFailureReason.unconfirmed,
        ),
      );
    });
    checkout.open({
      'key': order.publicToken,
      'order_id': order.orderId,
      'amount': order.amountPaise,
      'currency': order.currency,
      'name': Brand.name,
      'description': description,
      'prefill': {
        'name': displayName,
        'email': userEmail,
        'contact': userContact,
        'method': ?method?.razorpayMethod,
      },
      'config': ?method?.razorpayDisplayConfig(),
      'theme': {'color': '#16140F'},
    });
  }

  /// Opens the provider's hosted page in the browser, then, when the guest
  /// comes back to the app, asks the server for the payment's status. The
  /// return is never evidence of payment: only the ledger admits.
  Future<void> _openHostedOrganizerPage(
    _PaymentAttempt attempt,
    OrganizerCheckoutPayment payment,
    HostedPaymentPageAction page,
  ) async {
    try {
      if (payment.expiresAtMillis case final expires?
          when expires <= DateTime.now().millisecondsSinceEpoch) {
        throw const PaymentFailedException(
          'This checkout has expired. Please try again.',
        );
      }
      final uri = switch (page) {
        RedirectPaymentAction(:final url) => url,
        final FormPostPaymentAction form => form.continueUri(_publicSiteUrl),
      };
      if (!_ownsAttempt(attempt)) return;
      attempt.deadline = Timer(const Duration(minutes: 10), () {
        _failAttempt(
          attempt,
          const PaymentFailedException(
            'The payment took too long. Please check its status before retrying.',
            reason: PaymentFailureReason.unconfirmed,
          ),
        );
      });
      final returned = _hostedPageReturn();
      final opened = await _externalUrlLauncher(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const PaymentFailedException('Unable to open the payment page.');
      }
      await returned;
      if (!_ownsAttempt(attempt) || attempt.verifying) return;
      attempt.verifying = true;
      var current = await _organizerStatus(attempt, payment);
      for (var poll = 0; !current.admitted && poll < 5; poll++) {
        if (!(current.payment?.isConfirming ?? false)) break;
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!_ownsAttempt(attempt)) return;
        current = await _organizerStatus(attempt, payment);
      }
      if (!_ownsAttempt(attempt)) return;
      if (current.admitted) {
        _completeOrganizerAttempt(attempt, current.payment ?? payment);
        return;
      }
      final status = current.payment?.status;
      // Back without paying: the guest can open the same payment again.
      if (status == 'checkoutReady') {
        throw const PaymentCancelledException(
          context: BackendErrorContext(
            service: BackendService.payments,
            action: 'checkout',
            resource: 'payments',
          ),
        );
      }
      if (current.payment?.isConfirming ?? false) {
        throw const PaymentFailedException(
          'Your payment is being confirmed. Open the event again in a moment.',
          reason: PaymentFailureReason.unconfirmed,
        );
      }
      throw const PaymentFailedException(
        'The payment did not go through. Please try again.',
      );
    } catch (error, stackTrace) {
      // The caller awaits the attempt result, not this unawaited task;
      // _failAttempt forwards the normalized error and stack to that result.
      _failAttempt(
        attempt,
        _normalizePaymentError(
          error,
          stackTrace: stackTrace,
          fallbackMessage: 'Unable to open the payment page.',
        ),
        stackTrace,
      );
    }
  }

  /// The payment [paymentId] for [eventId] as the server has it now, rebuilt
  /// from our id alone, as a payment return link carries it. The server
  /// answers only for the signed-in guest's own payment, so another guest's
  /// or an unknown id fails rather than showing a stranger's payment.
  ///
  /// While this app's own attempt for the payment is still running, as when
  /// the provider's page hands the guest back through the link, this waits
  /// for that attempt instead of asking twice, and the attempt's caller
  /// leaves the outcome to the link (see [isShownByReturnLink]).
  Future<PaymentConfirmationData> organizerPaymentReturn({
    required String eventId,
    required String paymentId,
  }) async {
    if (!isOrganizerPaymentLinkId(paymentId)) {
      throw const PaymentFailedException('This payment link is not valid.');
    }
    _requireCurrentSession();
    var provider = '';
    final attempt = _activeAttempt;
    if (attempt != null &&
        attempt.paymentId == paymentId &&
        attempt.eventId == eventId) {
      _returnLinkPayments.add(paymentId);
      provider = attempt.provider;
      try {
        return await attempt.result.future;
      } on Object {
        // That error belongs to the attempt's caller. The server's status
        // says what the link shows: pending, unpaid or failed.
      }
      _requireCurrentSession();
    }
    Future<OrganizerCheckoutResponse> status() => _organizerCheckout(
      {'action': 'status', 'paymentId': paymentId, 'callback': null},
      eventId: eventId,
      paymentId: paymentId,
    );
    var current = await status();
    for (var poll = 0; !current.admitted && poll < 5; poll++) {
      if (!(current.payment?.isConfirming ?? false)) break;
      await Future<void>.delayed(const Duration(seconds: 2));
      _requireCurrentSession();
      current = await status();
    }
    _requireCurrentSession();
    final payment = current.payment;
    if (payment == null) {
      throw const PaymentFailedException('This payment is not available.');
    }
    if (payment.provider case final named?) {
      provider = named;
    } else if (payment.nextAction case final HostedPaymentPageAction page
        when provider.isEmpty) {
      provider = page.provider;
    }
    return PaymentConfirmationData(
      paymentId: payment.paymentId,
      orderId: payment.checkout?.orderId ?? payment.paymentId,
      amountInPaise: payment.amountPaise,
      currency: payment.currency,
      eventId: eventId,
      provider: provider,
      status: current.admitted
          ? PaymentStatus.completed
          : _returnLinkStatus(payment.status),
      returnOutcome: current.admitted
          ? null
          : switch (payment.status) {
              'refundPending' => PaymentReturnOutcome.refundPending,
              'refunded' => PaymentReturnOutcome.refunded,
              // Canceled too late for a refund: a due one is refundPending.
              'cancelled' => PaymentReturnOutcome.noRefund,
              'reviewRequired' => PaymentReturnOutcome.needsReview,
              _ => null,
            },
    );
  }

  /// Whether a payment return link took over the attempt that paid
  /// [paymentId]. Its screen then shows the outcome, so the attempt's
  /// caller neither navigates nor shows an error.
  bool isShownByReturnLink(String paymentId) =>
      _returnLinkPayments.contains(paymentId);

  Future<OrganizerCheckoutResponse> _organizerStatus(
    _PaymentAttempt attempt,
    OrganizerCheckoutPayment payment,
  ) => _organizerCheckout(
    {'action': 'status', 'paymentId': payment.paymentId, 'callback': null},
    eventId: attempt.eventId,
    paymentId: payment.paymentId,
  );

  Future<void> _onOrganizerSuccess(
    _PaymentAttempt attempt,
    OrganizerCheckoutPayment payment,
    OrganizerCheckout order,
    RazorpaySuccessResponse response,
  ) async {
    if (!_ownsAttempt(attempt) || attempt.verifying) return;
    if (response.orderId != null && response.orderId != order.orderId) return;
    final providerPaymentId = response.paymentId;
    final signature = response.signature;
    if (providerPaymentId == null ||
        response.orderId == null ||
        signature == null) {
      _failAttempt(attempt, const PaymentVerificationFailedException());
      return;
    }
    attempt.verifying = true;
    try {
      // The callback is verification input; only the server ledger admits.
      var current = await _organizerCheckout(
        {
          'action': 'status',
          'paymentId': payment.paymentId,
          'callback': {'paymentId': providerPaymentId, 'signature': signature},
        },
        eventId: attempt.eventId,
        paymentId: payment.paymentId,
      );
      for (var poll = 0; !current.admitted && poll < 5; poll++) {
        if (!(current.payment?.isConfirming ?? false)) break;
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!_ownsAttempt(attempt)) return;
        current = await _organizerCheckout(
          {
            'action': 'status',
            'paymentId': payment.paymentId,
            'callback': null,
          },
          eventId: attempt.eventId,
          paymentId: payment.paymentId,
        );
      }
      if (!_ownsAttempt(attempt)) return;
      if (!current.admitted) {
        throw const PaymentFailedException(
          'Your payment is being confirmed. Open the event again in a moment.',
          reason: PaymentFailureReason.unconfirmed,
        );
      }
      _completeOrganizerAttempt(
        attempt,
        current.payment ?? payment,
        orderId: order.orderId,
      );
    } catch (error, stackTrace) {
      // The caller awaits the attempt result, not this SDK callback;
      // _failAttempt forwards the normalized error and stack to that result.
      _failAttempt(
        attempt,
        _normalizePaymentError(
          error,
          stackTrace: stackTrace,
          fallbackMessage: 'Unable to complete the payment verification.',
          reason: PaymentFailureReason.unconfirmed,
        ),
        stackTrace,
      );
    }
  }

  void _completeOrganizerAttempt(
    _PaymentAttempt attempt,
    OrganizerCheckoutPayment payment, {
    String? orderId,
  }) {
    _releaseAttempt(attempt);
    attempt.result.complete(
      PaymentConfirmationData(
        paymentId: payment.paymentId,
        orderId: orderId ?? payment.checkout?.orderId ?? payment.paymentId,
        amountInPaise: payment.amountPaise,
        currency: payment.currency,
        eventId: attempt.eventId,
        provider: attempt.provider,
      ),
    );
  }

  Future<OrganizerCheckoutResponse> _organizerCheckout(
    Map<String, Object?> command, {
    required String eventId,
    String? paymentId,
    // Cancelling takes no payment, so its failures don't speak of one.
    bool paying = true,
  }) async {
    final result = await withBackendErrorContext(
      () => _functions
          .httpsCallable('managePublicEventCheckout')
          .call<Object?>(command),
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'organizer checkout',
        resource: 'payments',
      ),
      mapper: !paying
          ? null
          : _paymentErrorMapper(
              fallbackMessage: 'Unable to reach checkout right now.',
              // Reading a payment failed, which says nothing about the payment.
              reason: command['action'] == 'status'
                  ? PaymentFailureReason.unconfirmed
                  : PaymentFailureReason.notCompleted,
            ),
    );
    try {
      return OrganizerCheckoutResponse.fromCallableData(
        result.data,
        eventId: eventId,
        paymentId: paymentId,
      );
    } on OrganizerCheckoutFormatException {
      throw const PaymentVerificationFailedException();
    }
  }
}

/// How a return link shows a ledger status the server has not admitted.
PaymentStatus _returnLinkStatus(String status) => switch (status) {
  'refundPending' || 'refunded' || 'cancelled' => PaymentStatus.refunded,
  'expired' || 'failed' || 'reviewRequired' => PaymentStatus.failed,
  _ => PaymentStatus.pending,
};

String _newOrganizerRequestId() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
