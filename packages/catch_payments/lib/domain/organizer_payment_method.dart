/// The method a guest picks on Catch's payment page before Razorpay's SDK
/// checkout (an `SdkCheckoutAction` for razorpay). Razorpay's secure checkout
/// then opens on that method alone; card details never touch Catch. Hosted
/// provider pages offer their own methods.
enum OrganizerPaymentMethod {
  googlePay('upi', 'google_pay'),
  phonePe('upi', 'phonepe'),
  paytm('upi', 'paytm'),
  otherUpi('upi', null),
  card('card', null),
  netbanking('netbanking', null);

  const OrganizerPaymentMethod(this.razorpayMethod, this._upiApp);

  /// Razorpay `prefill.method` and instrument method.
  final String razorpayMethod;
  final String? _upiApp;

  /// Standard Checkout `config` that shows only this method's block.
  Map<String, Object?> razorpayDisplayConfig() => {
    'display': {
      'blocks': {
        'catch': {
          'name': 'Pay',
          'instruments': [
            {
              'method': razorpayMethod,
              if (_upiApp case final app?) ...{
                'flows': ['intent'],
                'apps': [app],
              },
            },
          ],
        },
      },
      'sequence': ['block.catch'],
      'preferences': {'show_default_blocks': false},
    },
  };
}
