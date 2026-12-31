import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/generated/structured_domain_copy.g.dart';
import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_event_checkout_controller.g.dart';

/// Paid seats for this event are sold through the organizer's own provider
/// account, so Catch never collects the guest's money. The checkout then
/// follows the server's `nextAction`: Razorpay in India, a hosted page such
/// as Khalti in Nepal. The server opens paid public registration only in a
/// currency one of its built payment routes charges, so the mode alone
/// decides; the route itself comes from the server's quote.
bool usesOrganizerCheckout(Event event) =>
    event.publicRegistrationMode == EventPublicRegistrationMode.paid;

/// What the app may sell for this event: paid seats, and paid waitlist
/// offers. An organizer-collected event sells both through the organizer's
/// checkout; an offer holder pays list price. Other paid seats are the
/// legacy Catch-collected path, which never runs in the default market's
/// currency.
({bool seats, bool offers}) paidSalesInApp(Event event) {
  if (usesOrganizerCheckout(event)) return (seats: true, offers: true);
  final catchCollects =
      event.currency.trim().toUpperCase() != defaultCurrencyCode;
  return (seats: catchCollects, offers: catchCollects);
}

/// The booking was paid to the organizer and is refunded from their account.
bool isOrganizerBooking(EventParticipation? participation) =>
    isOrganizerPaymentId(participation?.paymentId);

/// Action controller for organizer-routed paid bookings. The event dock runs
/// these through [EventBookingController]'s book and cancel mutations so the
/// booking UI keeps one pending and error state.
@riverpod
class OrganizerEventCheckoutController
    extends _$OrganizerEventCheckoutController {
  @override
  void build() {}

  /// Resumes or prepares the server-quoted organizer payment for [event], at
  /// no more than [shownPriceInPaise], the price the guest agreed to.
  Future<OrganizerCheckoutSession> prepare({
    required Event event,
    required UserProfile user,
    int? shownPriceInPaise,
  }) {
    _requireBookingSession(user);
    return ref
        .read(paymentRepositoryProvider)
        .prepareOrganizerCheckout(
          eventId: event.id,
          displayName: user.name,
          shownAmountPaise: shownPriceInPaise,
        );
  }

  /// Pays a prepared session: Razorpay with the [method] chosen on Catch's
  /// payment page, or the provider's hosted page, which needs none.
  ///
  /// Completes with null when the provider's page handed the guest back
  /// through the payment return link while this ran: that link's screen
  /// shows the outcome, so the caller neither navigates nor shows an error.
  Future<PaymentConfirmationData?> pay({
    required Event event,
    required UserProfile user,
    required OrganizerCheckoutSession session,
    required OrganizerPaymentMethod? method,
  }) async {
    _requireBookingSession(user);
    final payments = ref.read(paymentRepositoryProvider);
    final paymentId = session.payment.paymentId;
    try {
      final paid = await payments.payOrganizerCheckout(
        session: session,
        method: method,
        displayName: user.name,
        description:
            // copy:allow-inline(Composes governed event title and date separator copy)
            '${event.title}${StructuredDomainCopy.eventTitleDateSeparator}${event.shortDateLabel}',
        userEmail: user.email,
        userContact: user.phoneNumber,
      );
      return payments.isShownByReturnLink(paymentId) ? null : paid;
    } on Object {
      if (payments.isShownByReturnLink(paymentId)) return null;
      rethrow;
    }
  }

  /// Confirmation for a booking the server already admitted.
  PaymentConfirmationData alreadyBooked(OrganizerCheckoutSession session) =>
      ref.read(paymentRepositoryProvider).organizerConfirmation(session);

  void _requireBookingSession(UserProfile user) {
    final session = ref.read(authenticatedSessionProvider);
    final current = session.asData?.value;
    if (session.isLoading ||
        session.hasError ||
        current == null ||
        current.uid != user.uid) {
      throw const SignInRequiredException('book an event');
    }
  }

  Future<void> cancel({
    required Event event,
    required EventParticipation participation,
  }) {
    requireSignedInUid(ref, action: 'cancel a booking');
    final paymentId = participation.paymentId;
    if (!isOrganizerPaymentId(paymentId)) {
      throw const PaymentFailedException(
        'This booking has no organizer payment.',
      );
    }
    return ref
        .read(paymentRepositoryProvider)
        .cancelOrganizerBooking(eventId: event.id, paymentId: paymentId!);
  }
}
