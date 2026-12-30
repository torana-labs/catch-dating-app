import 'dart:convert';

import 'package:catch_events/data/private_event_setup_models.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/parts/host_organizer_bill_row.dart';
import 'package:flutter_test/flutter_test.dart';

// A missing currency reads the market catalog's default, not a fixed code,
// and a record's own currency always wins (GitHub #3186).

Map<String, Object?> _saleView({Object? currency = 'INR'}) => {
  'organizerId': 'lantern-lane',
  'paymentId': 'pp_1',
  'purpose': 'publicEvent',
  'month': '2026-12',
  'capturedAtMillis': DateTime.utc(2026, 12, 3, 13).millisecondsSinceEpoch,
  'currency': ?currency,
  'amountMinor': 120000,
  'refundedMinor': 0,
  'providerFeeMinor': 2832,
  'netMinor': 117168,
  'placeCount': 2,
  'status': 'paid',
  'eventId': 'quiz-night',
  'itemName': 'Quiz night',
  'guestName': 'Asha Verma',
  'providerPaymentId': 'pay_test_1',
  'version': 1,
};

Map<String, dynamic> _eventDocument({Object? currency}) => {
  'eventPolicy': jsonDecode(
    jsonEncode(
      EventPolicyBundle.openEvent(
        capacityLimit: 20,
        basePriceInPaise: 50000,
      ).toJson(),
    ),
  ),
  'currency': ?currency,
};

void main() {
  test('the catalog default currency is still rupees', () {
    expect(defaultCurrencyCode, 'INR');
  });

  group('a saved private event policy', () {
    test('without a currency reads the catalog default', () {
      final saved = PrivateEventSavedPolicy.fromEventDocument(
        _eventDocument(),
      )!;
      expect(saved.currency, defaultCurrencyCode);
      expect(saved.currency, 'INR');
    });

    test('keeps its own currency', () {
      expect(
        PrivateEventSavedPolicy.fromEventDocument(
          _eventDocument(currency: 'NPR'),
        )!.currency,
        'NPR',
      );
      expect(
        PrivateEventSavedPolicy.fromEventDocument(
          _eventDocument(currency: 'INR'),
        )!.currency,
        'INR',
      );
    });
  });

  group('a host sale', () {
    test('without a currency reads the catalog default', () {
      expect(
        HostSale.fromView(
          'lantern-lane',
          'pp_1',
          _saleView(currency: null),
        ).currency,
        'INR',
      );
      expect(
        HostSale.fromView(
          'lantern-lane',
          'pp_1',
          _saleView(currency: ''),
        ).currency,
        defaultCurrencyCode,
      );
    });

    test('keeps its own currency', () {
      expect(
        HostSale.fromView('lantern-lane', 'pp_1', _saleView()).currency,
        'INR',
      );
      expect(
        HostSale.fromView(
          'lantern-lane',
          'pp_1',
          _saleView(currency: 'AUD'),
        ).currency,
        'AUD',
      );
    });
  });

  group('organizer bill money', () {
    test('groups rupees the Indian way for English readers', () {
      expect(hostOrganizerMoney('en', 'INR').format(160000), '₹1,60,000');
      expect(hostOrganizerMoney('en_GB', 'INR').format(7400), '₹7,400');
    });

    test('keeps the reader locale for other currencies', () {
      // Today's answer, pinned: intl prints AUD in plain English as \$.
      expect(hostOrganizerMoney('en', 'AUD').format(160000), '\$160,000');
    });
  });
}
