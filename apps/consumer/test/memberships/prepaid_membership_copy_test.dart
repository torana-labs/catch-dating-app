import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_consumer_app/memberships/my_memberships_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/memberships/host_membership_copy.dart';
import 'package:catch_pages/memberships/host_membership_plan_sheet.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_checkout.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// Prepaid memberships (#2717) name the provider the member pays on, or
// neutral words, and never the subscription mandate or its provider.

const _paymentPage = 'https://pay.example.test/epayment/abc';
final _l10n = AppLocalizationsEn();

/// A prepaid NPR membership paid on [provider]; null drops the field.
HostMembership _prepaid({
  String? provider = 'khalti',
  String status = 'active',
  DateTime? periodEnd,
}) {
  final map = {
    ...membershipMap(status: status, prepaidAtPeriodEnd: 'remind'),
    'currency': 'NPR',
    'currentPeriodEndMillis':
        (periodEnd ?? testNow.add(const Duration(days: 2)))
            .millisecondsSinceEpoch,
  };
  if (provider == null) {
    map.remove('provider');
  } else {
    map['provider'] = provider;
  }
  return HostMembership.fromMap(testMembershipId, map);
}

Map<String, Object?> _checkout(String state) => {
  'checkoutId': 'hmc_CopyCopyCopyCopyCopy',
  'state': state,
  'authorizationUrl': state == 'open' ? _paymentPage : null,
  'expiresAtMillis': DateTime.now()
      .add(const Duration(minutes: 30))
      .millisecondsSinceEpoch,
  'membershipId': null,
  'membershipStatus': null,
};

MembershipRenewal _renewal(String state) => (
  membershipId: testMembershipId,
  checkout: HostMembershipCheckout.fromResponse(_checkout(state)),
  pending: null,
);

Widget _wrap(Widget child, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

Future<void> _pumpList(
  WidgetTester tester,
  HostMembership membership, {
  MembershipRenewal? renewal,
}) async {
  await tester.pumpWidget(
    _wrap(
      MyMembershipsList(
        data: CatchData.ready(
          MyMembershipsState.from(memberships: [membership]),
        ),
        now: testNow,
        onAction: (_, _) {},
        renewal: renewal,
        onRenewal: (_, _) {},
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

/// Answers every `manageHostMembershipCheckout` prepare with an open page.
class _Functions extends Fake implements FirebaseFunctions {
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    expect(name, 'manageHostMembershipCheckout');
    return _Callable();
  }
}

class _Callable extends Fake implements HttpsCallable {
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result<T>(_checkout('open') as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}

/// Pumps the join sheet for the test plan on [terms] and starts a checkout,
/// so the sheet shows its pending copy. Returns before starting when
/// [start] is false.
Future<void> _pumpJoinSheet(
  WidgetTester tester,
  HostMembershipPlanTerms terms, {
  bool start = true,
}) async {
  await tester.pumpWidget(
    _wrap(
      HostMembershipJoinSheet(plan: testPlan(), terms: terms),
      overrides: [
        firebaseFirestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
        firebaseFunctionsProvider.overrideWithValue(_Functions()),
        externalLinkControllerProvider.overrideWithValue(
          ExternalLinkController((
            uri, {
            mode = LaunchMode.platformDefault,
          }) async {
            return true;
          }),
        ),
      ],
    ),
  );
  await pumpFeatureUi(tester);
  if (!start) return;
  await tester.tap(find.textContaining('Join for'));
  await pumpFeatureUi(tester);
}

void _expectNoSubscriptionWording() {
  expect(find.textContaining('Razorpay'), findsNothing);
  expect(find.textContaining('mandate'), findsNothing);
  expect(find.textContaining('approved'), findsNothing);
  expect(find.textContaining('Renews'), findsNothing);
}

const _khaltiTerms = HostMembershipPlanTerms(
  currency: 'NPR',
  billing: HostMembershipBilling.prepaid,
  provider: CatalogPaymentProvider.khalti,
);

void main() {
  group('HostMembership provider', () {
    test('reads the catalog provider and its label', () {
      expect(_prepaid().provider, CatalogPaymentProvider.khalti);
      expect(_prepaid().provider?.label, 'Khalti');
      expect(testMembership().provider, CatalogPaymentProvider.razorpay);
    });

    test('an unknown or missing provider reads as none', () {
      for (final membership in [
        _prepaid(provider: 'someNewWallet'),
        _prepaid(provider: null),
      ]) {
        expect(membership.provider, isNull);
        expect(
          hostMembershipProviderName(_l10n, membership.provider),
          'the payment page',
        );
      }
    });
  });

  group('HostMembershipPlanTerms.forCurrency', () {
    test('INR plans are subscriptions', () {
      final terms = HostMembershipPlanTerms.forCurrency('INR');
      expect(terms.billing, HostMembershipBilling.subscription);
      expect(terms.currency, 'INR');
    });

    test('a subscription names the one provider its market has', () {
      expect(
        HostMembershipPlanTerms.forCurrency('INR').provider,
        CatalogPaymentProvider.razorpay,
      );
      expect(hostSubscriptionProviderName(null, currency: 'USD'), 'Stripe');
      expect(hostSubscriptionProviderName(null, currency: 'INR'), 'Razorpay');
      expect(
        hostSubscriptionProviderName(
          CatalogPaymentProvider.razorpay,
          currency: 'USD',
        ),
        'Razorpay',
      );
      // No market settles it: the record predates every other provider.
      expect(hostSubscriptionProviderName(null, currency: 'EUR'), 'Razorpay');
    });

    test('NPR plans are prepaid, and a market of several wallets names '
        'none', () {
      final terms = HostMembershipPlanTerms.forCurrency('NPR');
      expect(terms.isPrepaid, isTrue);
      expect(terms.provider, isNull);
    });
  });

  group('membership prices', () {
    test('INR output is unchanged from the INR-only formatter', () {
      for (final paise in [0, 49900, 499900, 1500000, 12345]) {
        expect(
          hostMembershipPrice(paise, currency: 'INR'),
          EventFormatters.priceInPaise(paise),
        );
      }
      expect(hostMembershipPrice(49900, currency: 'INR'), '₹499');
      expect(
        hostMembershipIntervalPrice(
          _l10n,
          49900,
          HostMembershipInterval.monthly,
          currency: 'INR',
        ),
        '₹499/mo',
      );
    });

    test('NPR formats as NPR', () {
      expect(hostMembershipPrice(49900, currency: 'NPR'), 'Rs 499');
      expect(
        hostMembershipIntervalPrice(
          _l10n,
          499900,
          HostMembershipInterval.annual,
          currency: 'NPR',
        ),
        _l10n.membershipsPricePerYear(price: 'Rs 4,999'),
      );
      expect(
        hostMembershipPlanPriceSummary(_l10n, testPlan(), currency: 'NPR'),
        'Rs 499/mo',
      );
    });

    test('savings total per currency and never add across them', () {
      final state = MyMembershipsState.from(
        memberships: [
          testMembership(savedInPaise: 50000),
          HostMembership.fromMap('hm_npr', {
            ...membershipMap(savedInPaise: 12000, memberPricedBookings: 1),
            'currency': 'NPR',
          }),
        ],
      );
      expect(state.savedTotals, [
        (currency: 'INR', amountInPaise: 50000),
        (currency: 'NPR', amountInPaise: 12000),
      ]);
    });
  });

  group('My memberships', () {
    testWidgets('a Khalti renewal names Khalti and no mandate', (tester) async {
      await _pumpList(tester, _prepaid(), renewal: _renewal('open'));
      expect(find.text('Finish paying on Khalti'), findsOneWidget);
      expect(
        find.text('Pay for your next period on Khalti, then come back here.'),
        findsOneWidget,
      );
      expect(find.text('Open Khalti again'), findsOneWidget);
      expect(find.text('I’ve paid · check status'), findsOneWidget);
      _expectNoSubscriptionWording();
    });

    testWidgets('a renewal that did not finish says not to pay again', (
      tester,
    ) async {
      await _pumpList(tester, _prepaid(), renewal: _renewal('expired'));
      expect(
        find.text(
          'Payment didn’t finish. If money left your account, don’t pay '
          'again. Your membership will renew, or you’ll get the money back.',
        ),
        findsOneWidget,
      );
      _expectNoSubscriptionWording();
    });

    testWidgets('an unknown provider reads the neutral fallback', (
      tester,
    ) async {
      await _pumpList(
        tester,
        _prepaid(provider: 'someNewWallet'),
        renewal: _renewal('open'),
      );
      expect(find.text('Finish paying on the payment page'), findsOneWidget);
      expect(find.text('Open the payment page again'), findsOneWidget);
      _expectNoSubscriptionWording();
    });

    testWidgets('prices and savings are in NPR', (tester) async {
      await _pumpList(tester, _prepaid());
      expect(find.text('Rs 499/mo'), findsOneWidget);
      expect(find.text('Renew for Rs 499'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
    });

    testWidgets('a prepaid period is paid through, a subscription renews', (
      tester,
    ) async {
      final end = testNow.add(const Duration(days: 2));
      await _pumpList(tester, _prepaid(periodEnd: end));
      expect(
        find.text('Paid through ${EventFormatters.longDate(end)}'),
        findsOneWidget,
      );
      expect(find.textContaining('Renews'), findsNothing);

      final subscription = testMembership();
      await _pumpList(tester, subscription);
      expect(
        find.text(
          'Renews ${EventFormatters.longDate(subscription.currentPeriodEnd!)}',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Paid through'), findsNothing);
    });

    testWidgets('an ended prepaid period asks for the next payment', (
      tester,
    ) async {
      await _pumpList(
        tester,
        _prepaid(
          status: 'past_due',
          periodEnd: testNow.subtract(const Duration(days: 1)),
        ),
      );
      expect(find.text('Your paid period ended'), findsOneWidget);
      expect(
        find.text(
          'Pay for the next period to keep your member price and perks.',
        ),
        findsOneWidget,
      );
      expect(find.text('Payment didn’t go through'), findsNothing);
      _expectNoSubscriptionWording();
    });
  });

  group('Join sheet', () {
    testWidgets('a Khalti prepaid plan names Khalti and no mandate', (
      tester,
    ) async {
      await _pumpJoinSheet(tester, _khaltiTerms, start: false);
      expect(find.text('Join for Rs 499/mo'), findsOneWidget);
      expect(find.text(_l10n.membershipsJoinPrepaidNote), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
      _expectNoSubscriptionWording();

      await tester.tap(find.textContaining('Join for'));
      await pumpFeatureUi(tester);
      expect(find.text('Finish paying on Khalti'), findsOneWidget);
      expect(
        find.text('Pay for your membership on Khalti, then come back here.'),
        findsOneWidget,
      );
      expect(find.text('Open Khalti again'), findsOneWidget);
      expect(find.text('I’ve paid · check status'), findsOneWidget);
      _expectNoSubscriptionWording();
    });

    testWidgets('a prepaid plan whose provider is unknown reads neutral', (
      tester,
    ) async {
      await _pumpJoinSheet(tester, HostMembershipPlanTerms.forCurrency('NPR'));
      expect(find.text('Finish paying on the payment page'), findsOneWidget);
      expect(find.text('Open the payment page again'), findsOneWidget);
      _expectNoSubscriptionWording();
    });

    testWidgets('a subscription plan keeps its Razorpay mandate copy', (
      tester,
    ) async {
      await _pumpJoinSheet(
        tester,
        HostMembershipPlanTerms.forCurrency('INR'),
        start: false,
      );
      expect(find.text('Join for ₹499/mo'), findsOneWidget);
      expect(
        find.text(
          _l10n.membershipsJoinMandateNote(
            provider: CatalogPaymentProvider.razorpay.label,
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(_l10n.membershipsJoinPrepaidNote), findsNothing);

      await tester.tap(find.textContaining('Join for'));
      await pumpFeatureUi(tester);
      expect(find.text('Finish on Razorpay'), findsOneWidget);
      expect(
        find.text(
          _l10n.membershipsJoinPendingBody(
            provider: CatalogPaymentProvider.razorpay.label,
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Open Razorpay again'), findsOneWidget);
      expect(find.text('I’ve approved it · check status'), findsOneWidget);
      expect(find.textContaining('Khalti'), findsNothing);
    });
  });
}
