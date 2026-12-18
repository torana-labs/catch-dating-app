import 'package:catch_dating_app/contexts/forms/domain/forms/form_definition_fields.dart';
import 'package:catch_dating_app/contexts/forms/domain/forms/host_form_payment.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:meta/meta.dart';

enum HostFormPaymentStatus {
  creatingOrder,
  orderUnknown,
  checkoutReady,
  verifying,
  captured,
  submitted,
  failed,
  expired,
  refundPending,
  refunded,
  reviewRequired,
}

enum HostFormPaymentFilter {
  all,
  pending,
  submitted,
  refunds,
  attention;

  List<HostFormPaymentStatus> get statuses => switch (this) {
    all => const [],
    pending => const [
      HostFormPaymentStatus.creatingOrder,
      HostFormPaymentStatus.orderUnknown,
      HostFormPaymentStatus.checkoutReady,
      HostFormPaymentStatus.verifying,
      HostFormPaymentStatus.captured,
    ],
    submitted => const [HostFormPaymentStatus.submitted],
    refunds => const [
      HostFormPaymentStatus.refundPending,
      HostFormPaymentStatus.refunded,
    ],
    attention => const [
      HostFormPaymentStatus.failed,
      HostFormPaymentStatus.expired,
      HostFormPaymentStatus.reviewRequired,
    ],
  };
}

/// Minimal financial projection; unfinished answers and identity stay private.
@immutable
class HostFormPaymentRecord {
  const HostFormPaymentRecord({
    required this.paymentId,
    required this.status,
    required this.mode,
    required this.amountPaise,
    required this.refundedAmountPaise,
    this.currency = defaultCurrencyCode,
    required this.createdAt,
    required this.updatedAt,
    required this.receipt,
    this.capturedAt,
    this.submittedAt,
    this.responseId,
    this.providerOrderId,
    this.providerPaymentId,
    this.providerRefundId,
  });

  factory HostFormPaymentRecord.fromMap(Map<Object?, Object?> map) {
    final amount = map['amountPaise'];
    final refunded = map['refundedAmountPaise'];
    final currency = map['currency'];
    if (!isPaymentCurrencyCode(currency) ||
        amount is! int ||
        amount < 100 ||
        amount > 10000000 ||
        refunded is! int ||
        refunded < 0 ||
        refunded > amount) {
      throw const FormatException('Invalid form payment amounts.');
    }
    return HostFormPaymentRecord(
      paymentId: formDefinitionRequiredString(map, 'paymentId'),
      status: formDefinitionEnumByName(
        HostFormPaymentStatus.values,
        formDefinitionRequiredString(map, 'status'),
        'payment status',
      ),
      mode: formDefinitionEnumByName(
        HostFormPaymentMode.values,
        formDefinitionRequiredString(map, 'mode'),
        'payment mode',
      ),
      amountPaise: amount,
      refundedAmountPaise: refunded,
      currency: currency! as String,
      createdAt: formDefinitionDateTimeFromMillis(map, 'createdAtMillis'),
      updatedAt: formDefinitionDateTimeFromMillis(map, 'updatedAtMillis'),
      capturedAt: formDefinitionNullableDateTimeFromMillis(
        map['capturedAtMillis'],
      ),
      submittedAt: formDefinitionNullableDateTimeFromMillis(
        map['submittedAtMillis'],
      ),
      receipt: formDefinitionRequiredString(map, 'receipt'),
      responseId: formDefinitionNullableString(map['responseId']),
      providerOrderId: formDefinitionNullableString(map['providerOrderId']),
      providerPaymentId: formDefinitionNullableString(map['providerPaymentId']),
      providerRefundId: formDefinitionNullableString(map['providerRefundId']),
    );
  }
  final String paymentId;
  final HostFormPaymentStatus status;
  final HostFormPaymentMode mode;

  /// In [currency]'s minor units, whatever the name says.
  final int amountPaise;
  final int refundedAmountPaise;

  /// The ISO 4217 code the payment was made in.
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? capturedAt;
  final DateTime? submittedAt;
  final String receipt;
  final String? responseId;
  final String? providerOrderId;
  final String? providerPaymentId;
  final String? providerRefundId;
}
