import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a paid offer defaults to the organizer market currency', () {
    expect(
      organizerMarketCurrency(
        buildOrganizer(
          locationCityId: 'np-p3-kathmandu',
          locationMarketId: 'np-p3-kathmandu',
        ),
      ),
      'NPR',
    );
    expect(
      organizerMarketCurrency(
        buildOrganizer(
          locationCityId: 'in-mh-mumbai',
          locationMarketId: 'in-mh-mumbai',
        ),
      ),
      'INR',
    );
  });

  test('an empty time zone suggests the one the organizer is in', () {
    expect(
      organizerMarketTimeZone(
        buildOrganizer(
          locationCityId: 'np-p3-kathmandu',
          locationMarketId: 'np-p3-kathmandu',
        ),
      ),
      'Asia/Kathmandu',
    );
    expect(organizerMarketTimeZone(null), defaultTimeZone);
  });

  test('the catalog default stands in without an organizer market', () {
    expect(organizerMarketCurrency(null), defaultCurrencyCode);
    expect(
      organizerMarketCurrency(
        buildOrganizer(locationCityId: '', locationMarketId: ''),
      ),
      defaultCurrencyCode,
    );
  });
}
