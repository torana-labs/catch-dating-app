import 'package:meta/meta.dart';

/// The ledger a guest payment belongs to, as `manageOrganizerRefunds` names
/// it: a public event ticket, an event offer or a paid form.
enum OrganizerRefundSource { publicEvent, offer, form }

/// What the refunds callable is asked to do.
enum OrganizerRefundAction { list, confirm }

/// A refund the organizer owes a guest and has to make by hand, because the
/// payment's provider has no refund API (#2718). The organizer refunds the
/// guest in their own provider dashboard, then confirms it; only then does
/// the guest see the payment as refunded. Names the guest and what they paid
/// for as Sales does; carries no contact details or provider ids.
@immutable
class OrganizerRefund {
  const OrganizerRefund({
    required this.source,
    required this.paymentId,
    required this.amountMinor,
    required this.currency,
    required this.dueSince,
    this.guestName,
    this.itemName,
  });

  final OrganizerRefundSource source;
  final String paymentId;

  /// The full amount to refund, in [currency]'s minor units.
  final int amountMinor;

  /// ISO 4217 code of [amountMinor]: the payment's own currency, which can
  /// differ from the organizer's home currency.
  final String currency;

  /// When the refund became due: the cancellation request, or the payment's
  /// last update when there is none.
  final DateTime dueSince;

  /// Who paid; null when the payment names nobody.
  final String? guestName;

  /// The event, offer or form paid for; null when the payment names nothing.
  final String? itemName;

  /// Whole days the refund has waited at [now]; never negative.
  int daysDueAt(DateTime now) {
    final days = now.difference(dueSince).inDays;
    return days < 0 ? 0 : days;
  }

  @override
  bool operator ==(Object other) =>
      other is OrganizerRefund &&
      other.source == source &&
      other.paymentId == paymentId &&
      other.amountMinor == amountMinor &&
      other.currency == currency &&
      other.dueSince == dueSince &&
      other.guestName == guestName &&
      other.itemName == itemName;

  @override
  int get hashCode => Object.hash(
    source,
    paymentId,
    amountMinor,
    currency,
    dueSince,
    guestName,
    itemName,
  );
}

/// The refund the organizer tried to confirm is no longer waiting for one:
/// it was confirmed already, or its payment changed. Nothing was recorded.
final class OrganizerRefundNotPendingException implements Exception {
  const OrganizerRefundNotPendingException(this.paymentId);

  final String paymentId;
}
