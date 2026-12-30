import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'event setup requires reviewed server expiry and cannot fabricate it',
    () {
      final unavailable = HostOfferEventConfiguration.fromCallableData({
        'organizerId': 'organizer',
        'eventId': 'private-one',
        'eventSourceRevision': 2,
        'startsAtMillis': 1800000000000,
        'nowMillis': 1799990000000,
        'paymentTerms': null,
        'suggestedExpiresAtMillis': null,
      });
      expect(unavailable.suggestedExpiresAt, isNull);
      expect(
        () => HostOfferEventConfiguration.fromCallableData({
          'organizerId': 'organizer',
          'eventId': 'private-one',
          'eventSourceRevision': 2,
          'startsAtMillis': 1800000000000,
          'nowMillis': 1799990000000,
          'paymentTerms': null,
          'suggestedExpiresAtMillis': 1800000000001,
        }),
        throwsFormatException,
      );
    },
  );
}
