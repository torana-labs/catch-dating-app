import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/organizer_event_checkout_controller.dart';
import 'package:catch_test_support/events_test_helpers.dart' as events;
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

/// Paid seats with paid public registration are sold through the
/// organizer's own checkout in any currency the server opens it in. Other
/// paid seats in the default market's currency are unavailable up front,
/// never charged by Catch.
void main() {
  final now = DateTime(2026, 7, 21, 9);
  final event = events.buildEvent(
    priceInPaise: 15000,
    startTime: now.add(const Duration(days: 1)),
  );

  EventDetailBookingDockState dock({
    required bool seats,
    bool offers = true,
    EventParticipation? participation,
  }) => eventDetailBookingDockStateFrom(
    l10n: _l10n,
    event: event,
    userProfile: events.buildUser(),
    participation: participation,
    now: now,
    hasInviteCode: false,
    supportsPaidBookings: true,
    paidSeatsSoldInApp: seats,
    paidOffersSoldInApp: offers,
  );

  test('organizer-sold paid seats keep the book action', () {
    final state = dock(seats: true);
    expect(state.primaryAction, EventDetailBookingDockAction.book);
    expect(state.label, 'Book event');
    expect(
      state.catchLine,
      'After the event, stay in touch with anyone who went',
    );
  });

  test('other paid seats are unavailable with a reason before any tap', () {
    final state = dock(seats: false);
    expect(state.primaryAction, EventDetailBookingDockAction.none);
    expect(state.label, 'Paid booking unavailable');
    expect(
      state.catchLine,
      'The organiser hasn’t opened paid booking in the app for this event.',
    );
    expect(state.isPrimaryActionEnabled, isFalse);
  });

  test('paid waitlist offers cannot be accepted when offers are not sold', () {
    final offer = events.buildEventParticipation(
      event: event,
      uid: 'runner-1',
      status: EventParticipationStatus.waitlisted,
      waitlistOfferStatus: EventWaitlistOfferStatus.active,
      waitlistOfferExpiresAt: now.add(const Duration(hours: 1)),
    );
    final blocked = dock(seats: true, offers: false, participation: offer);
    expect(blocked.primaryAction, EventDetailBookingDockAction.none);
    expect(blocked.label, 'Paid booking unavailable');
    // Declining stays possible.
    expect(
      blocked.secondaryAction,
      EventDetailBookingDockAction.declineWaitlistOffer,
    );

    final allowed = dock(seats: true, participation: offer);
    expect(
      allowed.primaryAction,
      EventDetailBookingDockAction.acceptWaitlistOffer,
    );
  });

  group('paidSalesInApp', () {
    Event paid(String currency, {required bool publicPaid}) => events
        .buildEvent(priceInPaise: 15000, currency: currency, startTime: now)
        .copyWith(
          publicRegistrationEnabled: publicPaid,
          publicRegistrationMode: publicPaid
              ? EventPublicRegistrationMode.paid
              : null,
        );

    test(
      'a Nepal event with paid registration uses the organizer checkout',
      () {
        final event = paid('NPR', publicPaid: true);
        expect(usesOrganizerCheckout(event), isTrue);
        // Its waitlist offers are paid on the website, not on the old path.
        expect(paidSalesInApp(event), (seats: true, offers: false));
      },
    );

    test('an Indian event with paid registration sells the same way', () {
      final event = paid('INR', publicPaid: true);
      expect(usesOrganizerCheckout(event), isTrue);
      expect(paidSalesInApp(event), (seats: true, offers: false));
    });

    test('other paid seats in the default currency are unavailable', () {
      final event = paid('INR', publicPaid: false);
      expect(usesOrganizerCheckout(event), isFalse);
      expect(paidSalesInApp(event), (seats: false, offers: false));
    });

    test('other paid seats elsewhere keep the Catch-collected path', () {
      final event = paid('USD', publicPaid: false);
      expect(usesOrganizerCheckout(event), isFalse);
      expect(paidSalesInApp(event), (seats: true, offers: true));
    });
  });
}
