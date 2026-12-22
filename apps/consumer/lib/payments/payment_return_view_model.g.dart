// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payment_return_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The payment a return link names, as the server has it now. The link
/// carries only our ledger id, so this works with the app cold, and one
/// read per link serves however often the platform delivers it. While this
/// app's own attempt for the payment is still running, the repository waits
/// for that attempt instead of asking the server again.

@ProviderFor(paymentReturn)
final paymentReturnProvider = PaymentReturnFamily._();

/// The payment a return link names, as the server has it now. The link
/// carries only our ledger id, so this works with the app cold, and one
/// read per link serves however often the platform delivers it. While this
/// app's own attempt for the payment is still running, the repository waits
/// for that attempt instead of asking the server again.

final class PaymentReturnProvider
    extends
        $FunctionalProvider<
          AsyncValue<PaymentConfirmationData>,
          PaymentConfirmationData,
          FutureOr<PaymentConfirmationData>
        >
    with
        $FutureModifier<PaymentConfirmationData>,
        $FutureProvider<PaymentConfirmationData> {
  /// The payment a return link names, as the server has it now. The link
  /// carries only our ledger id, so this works with the app cold, and one
  /// read per link serves however often the platform delivers it. While this
  /// app's own attempt for the payment is still running, the repository waits
  /// for that attempt instead of asking the server again.
  PaymentReturnProvider._({
    required PaymentReturnFamily super.from,
    required ({String eventId, String paymentId}) super.argument,
  }) : super(
         retry: null,
         name: r'paymentReturnProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$paymentReturnHash();

  @override
  String toString() {
    return r'paymentReturnProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<PaymentConfirmationData> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<PaymentConfirmationData> create(Ref ref) {
    final argument = this.argument as ({String eventId, String paymentId});
    return paymentReturn(
      ref,
      eventId: argument.eventId,
      paymentId: argument.paymentId,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is PaymentReturnProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$paymentReturnHash() => r'25a0fdf82932559a4db996545ef23e8bab27eb19';

/// The payment a return link names, as the server has it now. The link
/// carries only our ledger id, so this works with the app cold, and one
/// read per link serves however often the platform delivers it. While this
/// app's own attempt for the payment is still running, the repository waits
/// for that attempt instead of asking the server again.

final class PaymentReturnFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<PaymentConfirmationData>,
          ({String eventId, String paymentId})
        > {
  PaymentReturnFamily._()
    : super(
        retry: null,
        name: r'paymentReturnProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The payment a return link names, as the server has it now. The link
  /// carries only our ledger id, so this works with the app cold, and one
  /// read per link serves however often the platform delivers it. While this
  /// app's own attempt for the payment is still running, the repository waits
  /// for that attempt instead of asking the server again.

  PaymentReturnProvider call({
    required String eventId,
    required String paymentId,
  }) => PaymentReturnProvider._(
    argument: (eventId: eventId, paymentId: paymentId),
    from: this,
  );

  @override
  String toString() => r'paymentReturnProvider';
}
