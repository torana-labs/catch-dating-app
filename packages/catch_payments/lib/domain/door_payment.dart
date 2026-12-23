import 'package:meta/meta.dart';

/// How a guest paid staff at the door.
enum DoorPaymentMethod { cash, localTransfer }

/// Money staff took from one guest, as they entered it.
@immutable
class DoorPaymentEntry {
  const DoorPaymentEntry({
    required this.method,
    required this.amountMinor,
    required this.currency,
    this.reference,
    this.note,
  }) : assert(amountMinor > 0),
       assert(
         (method == DoorPaymentMethod.localTransfer) == (reference != null),
         'A transfer has a reference and cash has none.',
       );

  final DoorPaymentMethod method;

  /// What staff took, in minor units of [currency].
  final int amountMinor;
  final String currency;

  /// The transfer's reference, as the guest's app shows it.
  final String? reference;
  final String? note;
}

/// The server's answer once a door payment is recorded.
@immutable
class DoorPaymentReceipt {
  const DoorPaymentReceipt({
    required this.paymentId,
    required this.alreadyRecorded,
    required this.referenceLooksRight,
  });

  final String paymentId;

  /// This entry had already arrived, so nothing was added.
  final bool alreadyRecorded;

  /// False when the reference does not look like the ones this transfer
  /// method gives. The payment is recorded either way.
  final bool referenceLooksRight;
}

/// The same entry was already recorded with other details, so the change was
/// not saved.
class DoorPaymentAlreadyRecordedException implements Exception {
  const DoorPaymentAlreadyRecordedException();
}
