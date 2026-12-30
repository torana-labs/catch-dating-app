import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_customer_revenue.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_body.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../people/people_test_pump.dart';
import '../support/people/people_fixtures.dart';

// Host reads the market catalog's default currency where it used to name
// rupees, and a record's own currency where it has one (GitHub #3186).

HostAudienceContactDetail _detailSpending(
  List<HostCustomerRevenueAmount> amounts,
) {
  final base = peopleDetail();
  return HostAudienceContactDetail(
    organizerId: base.organizerId,
    contactId: base.contactId,
    displayName: base.displayName,
    sourceDisplayName: base.sourceDisplayName,
    displayNameOverride: base.displayNameOverride,
    phoneE164: base.phoneE164,
    email: base.email,
    linkedAccount: base.linkedAccount,
    identityState: base.identityState,
    identityConfidence: base.identityConfidence,
    ambiguousCandidateCount: base.ambiguousCandidateCount,
    whatsappAdminSuppressed: base.whatsappAdminSuppressed,
    whatsappPermission: base.whatsappPermission,
    origins: base.origins,
    originsTruncated: base.originsTruncated,
    traits: base.traits,
    revenue: HostCustomerRevenue(
      coverage: HostCustomerRevenueCoverage.exact,
      amounts: amounts,
    ),
    events: base.events,
    eventsTruncated: base.eventsTruncated,
    timeline: base.timeline,
    timelineTruncated: base.timelineTruncated,
    timelineCoverage: base.timelineCoverage,
    revision: base.revision,
  );
}

HostPersonState _person(
  List<HostCustomerRevenueAmount> amounts, {
  String marketCurrency = defaultCurrencyCode,
}) => HostPersonState(
  status: HostPersonStatus.ready,
  detail: _detailSpending(amounts),
  marketCurrency: marketCurrency,
);

Future<void> _pumpSpent(WidgetTester tester, HostPersonState state) =>
    pumpPeopleBody(
      tester,
      CatchPageBody(
        child: HostPersonBody(
          state: state,
          onMessage: () {},
          onAddTag: () {},
          onRetryHistory: () {},
          onRetry: () {},
          onRetryCalls: () {},
        ),
      ),
    );

void main() {
  group('a new event', () {
    final draft = EventDraft(
      id: 'draft-1',
      organizerId: 'club-1',
      savedAt: DateTime(2026, 12, 2),
      price: '499',
      capacity: '20',
    );

    test('is priced in the catalog default currency, still rupees', () {
      expect(createCurrency, defaultCurrencyCode);
      expect(createCurrency, 'INR');
    });

    test('sends its terms in that currency', () {
      for (final includePolicy in [false, true]) {
        final terms = createAdmissionTerms(
          draft,
          refundPolicy: 'standard',
          includePolicy: includePolicy,
        );
        expect(terms.currency, 'INR');
        expect(terms.priceInPaise, 49900);
      }
    });
  });

  group('what a person spent', () {
    test('is their total in the catalog default currency until the '
        'organizer is known', () {
      final person = _person(const [
        HostCustomerRevenueAmount(currency: 'NPR', amountMinor: 250000),
        HostCustomerRevenueAmount(currency: 'INR', amountMinor: 349400),
      ]);
      expect(person.marketCurrency, defaultCurrencyCode);
      expect(person.spent, (currency: 'INR', amountMinor: 349400));
    });

    test("is their total in the organizer's market currency", () {
      final person = _person(const [
        HostCustomerRevenueAmount(currency: 'INR', amountMinor: 349400),
        HostCustomerRevenueAmount(currency: 'NPR', amountMinor: 250000),
      ], marketCurrency: 'NPR');
      expect(person.spent, (currency: 'NPR', amountMinor: 250000));
    });

    test('is unknown when they only spent in another currency', () {
      final person = _person(const [
        HostCustomerRevenueAmount(currency: 'AUD', amountMinor: 12000),
      ]);
      expect(person.spent, isNull);
    });

    testWidgets('prints Indian rupees exactly as before, grouped the Indian '
        'way', (tester) async {
      await _pumpSpent(
        tester,
        _person(const [
          HostCustomerRevenueAmount(currency: 'INR', amountMinor: 12600000),
        ]),
      );
      expect(
        find.text(AppLocalizationsEn().hostPeopleStatSpent),
        findsOneWidget,
      );
      expect(find.text('₹1,26,000'), findsOneWidget);
    });

    testWidgets('prints Nepali rupees in their own currency', (tester) async {
      await _pumpSpent(
        tester,
        _person(const [
          HostCustomerRevenueAmount(currency: 'INR', amountMinor: 12600000),
          HostCustomerRevenueAmount(currency: 'NPR', amountMinor: 12600000),
        ], marketCurrency: 'NPR'),
      );
      expect(
        find.text(AppLocalizationsEn().hostPeopleStatSpent),
        findsOneWidget,
      );
      expect(find.text('₹1,26,000'), findsNothing);
      expect(find.text('Rs126,000'), findsOneWidget);
    });

    testWidgets("divides by the currency's own minor unit", (tester) async {
      await _pumpSpent(
        tester,
        _person(const [
          HostCustomerRevenueAmount(currency: 'JPY', amountMinor: 126000),
        ], marketCurrency: 'JPY'),
      );
      expect(find.text('¥126,000'), findsOneWidget);
    });
  });

  group('sales money', () {
    test('groups rupees the Indian way for English readers', () {
      expect(hostSalesMoney('en', 'INR', 14800000), '₹1,48,000');
      expect(hostSalesMoney('en-GB', 'INR', 14800000), '₹1,48,000');
    });

    test('keeps the reader locale for other currencies', () {
      // Today's answer, pinned: intl prints AUD in plain English as \$.
      expect(hostSalesMoney('en', 'AUD', 14800000), '\$148,000');
    });

    test('Nepal rupees keep the reader locale and their paisa', () {
      expect(hostSalesMoney('en', 'NPR', 14800000), 'Rs148,000');
      expect(hostSalesMoney('en', 'NPR', 7075), 'Rs70.75');
    });
  });

  group('program bill money', () {
    test('rupees still print the Indian way', () {
      expect(hostProgramMoney(12600000, 'INR'), '₹1,26,000');
    });

    test('other currencies are not grouped as rupees', () {
      expect(hostProgramMoney(12600000, 'USD'), '\$126,000');
    });
  });
}
