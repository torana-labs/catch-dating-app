import 'package:catch_events/domain/event.dart';

extension ExternalBookingProviderX on ExternalBookingProvider {
  /// The platform's own name, for "Get tickets on …"; null for a generic
  /// link and for Catch itself.
  String? get platformName => switch (this) {
    ExternalBookingProvider.luma => 'Luma',
    ExternalBookingProvider.eventbrite => 'Eventbrite',
    ExternalBookingProvider.partiful => 'Partiful',
    ExternalBookingProvider.posh => 'Posh',
    ExternalBookingProvider.bookmyshow => 'BookMyShow',
    ExternalBookingProvider.district => 'District',
    ExternalBookingProvider.sortmyscene => 'Sort My Scene',
    ExternalBookingProvider.airbnb => 'Airbnb',
    ExternalBookingProvider.generic ||
    ExternalBookingProvider.catchPlatform => null,
  };
}

String eventBookingAuthorityToJson(EventBookingAuthority value) =>
    value == EventBookingAuthority.catchPlatform ? 'catch' : value.name;

EventBookingAuthority eventBookingAuthorityFromJson(String value) =>
    value == 'catch'
    ? EventBookingAuthority.catchPlatform
    : EventBookingAuthority.values.byName(value);

String externalBookingProviderToJson(ExternalBookingProvider value) =>
    value == ExternalBookingProvider.catchPlatform ? 'catch' : value.name;

ExternalBookingProvider externalBookingProviderFromJson(String value) =>
    value == 'catch'
    ? ExternalBookingProvider.catchPlatform
    : ExternalBookingProvider.values.byName(value);

/// The current booking status of a specific event from one user's perspective.
enum EventSignUpStatus {
  /// Event is upcoming, not full, and the user hasn't signed up.
  eligible,

  /// The user has already signed up.
  signedUp,

  /// The event is full and the user is not on the waitlist.
  full,

  /// The event is full and the user is on the waitlist.
  waitlisted,

  /// The user attended this event.
  attended,

  /// The event has started (or ended) and the user did not sign up.
  past,

  /// The user does not meet the event's eligibility constraints (age or gender cap).
  ineligible,
}
