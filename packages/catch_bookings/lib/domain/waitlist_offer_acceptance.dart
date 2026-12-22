import 'package:catch_payments/payments.dart';

/// What accepting a waitlist offer leaves the guest to do.
sealed class WaitlistOfferAcceptance {
  const WaitlistOfferAcceptance();
}

/// The offer booked its seat. A paid offer sold through Catch's legacy
/// checkout carries that checkout's [payment] receipt; a free offer has none.
final class WaitlistOfferBooked extends WaitlistOfferAcceptance {
  const WaitlistOfferBooked([this.payment]);

  final PaymentConfirmationData? payment;
}

/// The offer is accepted and holds its seat until it expires; the guest pays
/// list price through the organizer's own checkout. Accepting again is safe:
/// the server keeps the accepted offer, and the checkout resumes any payment
/// the guest started.
final class WaitlistOfferAwaitingOrganizerPayment
    extends WaitlistOfferAcceptance {
  const WaitlistOfferAwaitingOrganizerPayment();
}
