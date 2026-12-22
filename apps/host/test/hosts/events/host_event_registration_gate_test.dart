import 'package:catch_host_app/events/access/host_event_manage_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('standalone registration follows the catalog and keeps each market', () {
    // Before the catalog the Host allowed INR only; each market keeps that.
    const before = {
      'INR': true,
      'NPR': false,
      'AUD': false,
      'USD': false,
      'GBP': false,
    };
    for (final MapEntry(key: currency, value: allowed) in before.entries) {
      expect(
        standaloneRegistrationCurrency(currency),
        allowed,
        reason: currency,
      );
    }
  });
}
