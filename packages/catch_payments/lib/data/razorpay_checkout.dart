import 'package:catch_payments/data/payment_next_action.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'razorpay_checkout.g.dart';

typedef RazorpaySuccessHandler =
    Future<void> Function(RazorpaySuccessResponse response);
typedef RazorpayFailureHandler =
    void Function(RazorpayFailureResponse response);
typedef RazorpayCheckoutFactory = RazorpayCheckout Function();

final class RazorpaySuccessResponse {
  const RazorpaySuccessResponse({
    required this.paymentId,
    required this.orderId,
    required this.signature,
  });

  final String? paymentId;
  final String? orderId;
  final String? signature;
}

final class RazorpayFailureResponse {
  const RazorpayFailureResponse({required this.isCancelled, this.message});

  final bool isCancelled;
  final String? message;
}

/// Consumer-owned adapter boundary for the native Razorpay SDK.
///
/// The shared Catch package only depends on this contract. Installable app
/// packages opt into the native SDK by overriding
/// [razorpayCheckoutFactoryProvider].
abstract interface class RazorpayCheckout {
  void configure({
    required RazorpaySuccessHandler onSuccess,
    required RazorpayFailureHandler onFailure,
  });

  void open(Map<String, dynamic> options);

  void clear();
}

/// Host and non-native shells intentionally have no Razorpay implementation.
// keepalive: account-free: the native checkout factory is fixed by the
// installable app root.
@Riverpod(keepAlive: true)
RazorpayCheckoutFactory? razorpayCheckoutFactory(Ref ref) => null;

/// Opens each provider's own checkout SDK, keyed by the catalog provider id
/// an [SdkCheckoutAction] names. Razorpay is the only SDK provider today;
/// another adds its adapter here and a required opener to [open], so every
/// caller must say how it opens that provider's checkout.
final class ProviderCheckoutFactory {
  const ProviderCheckoutFactory({this._razorpay});

  final RazorpayCheckoutFactory? _razorpay;

  /// Whether this app can open [provider]'s SDK checkout. Host and
  /// non-native shells install no adapter, so they can open none.
  bool supports(String provider) => switch (provider) {
    SdkCheckoutAction.razorpay => _razorpay != null,
    _ => false,
  };

  /// Creates a fresh checkout for [action]'s provider and hands it to that
  /// provider's opener. A provider this app has no adapter for throws
  /// [PaidBookingUnsupportedException], the path every other step this app
  /// cannot follow takes.
  R open<R>(
    SdkCheckoutAction action, {
    required R Function(RazorpayCheckout checkout) razorpay,
  }) => switch ((action.provider, _razorpay)) {
    (SdkCheckoutAction.razorpay, final factory?) => razorpay(factory()),
    _ => throw const PaidBookingUnsupportedException(),
  };
}
