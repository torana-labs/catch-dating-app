import 'package:catch_events/data/event_calendar_links.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_location_links.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'payment_confirmation_controller.g.dart';

// keepalive: account-free: payment confirmation actions coordinate shared
// calendar, link, and share side effects after checkout.
@Riverpod(keepAlive: true)
PaymentConfirmationController paymentConfirmationController(Ref ref) {
  return PaymentConfirmationController(
    calendar: ref.watch(eventCalendarControllerProvider),
    links: ref.watch(externalLinkControllerProvider),
  );
}

class PaymentConfirmationController {
  const PaymentConfirmationController({
    required this._calendar,
    required this._links,
  });

  final EventCalendarController _calendar;
  final ExternalLinkController _links;

  Future<bool> addToCalendar(Event event) => _calendar.addToCalendar(event);

  Future<bool> openDirections(Event event) =>
      _links.openExternal(directionsUri(event));

  Future<bool> openCheckout(Uri checkoutUrl) =>
      _links.openExternal(checkoutUrl);

  static Uri directionsUri(Event event) => directionsUriForEvent(event);
}
