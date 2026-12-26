import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/memberships/host_membership_plan_sheet.dart';
import 'package:catch_pages/memberships/host_membership_plans_section.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// A published plan's own `terms` (#2717) decide the join sheet's currency,
// billing and provider; a plan without them reads its market's terms, and
// terms this app cannot read count as absent.

final _l10n = AppLocalizationsEn();

const _khalti = {'currency': 'NPR', 'billing': 'prepaid', 'provider': 'khalti'};
const _razorpay = {
  'currency': 'INR',
  'billing': 'subscription',
  'provider': 'razorpay',
};

/// The test plan's document with [terms]; null leaves the key out.
Map<String, Object?> _planDoc(Object? terms) => {...planMap(), 'terms': ?terms};

HostMembershipPlan _plan(Object? terms) =>
    HostMembershipPlan.fromMap(testPlanId, _planDoc(terms));

Map<String, Object?> _openCheckout() => {
  'checkoutId': 'hmc_TermsTermsTermsTerms',
  'state': 'open',
  'authorizationUrl': 'https://pay.example.test/epayment/terms',
  'expiresAtMillis': DateTime.now()
      .add(const Duration(minutes: 30))
      .millisecondsSinceEpoch,
  'membershipId': null,
  'membershipStatus': null,
};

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
      _Result<T>(_openCheckout() as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}

/// Pumps the plan sheet as the organizer page opens it, for a published
/// plan document carrying [terms], in a market pricing in [currency].
Future<void> _pumpPlanSheet(
  WidgetTester tester, {
  required Object? terms,
  required String currency,
}) async {
  final firestore = FakeFirebaseFirestore();
  await firestore
      .collection('hostMembershipPlans')
      .doc(testPlanId)
      .set(_planDoc(terms));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firebaseFirestoreProvider.overrideWithValue(firestore),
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
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: Scaffold(
          body: SingleChildScrollView(
            child: HostMembershipPlanSheet(
              organizerId: 'organizer-1',
              planId: testPlanId,
              currency: currency,
            ),
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _startJoin(WidgetTester tester) async {
  await tester.tap(find.textContaining('Join for'));
  await pumpFeatureUi(tester);
}

void main() {
  group('HostMembershipPlan terms', () {
    test('reads Khalti prepaid NPR terms', () {
      final plan = _plan(_khalti);
      final terms = plan.terms!;
      expect(terms.currency, 'NPR');
      expect(terms.billing, HostMembershipBilling.prepaid);
      expect(terms.provider, CatalogPaymentProvider.khalti);
      expect(plan.termsOr('INR'), same(terms));
    });

    test('a plan without terms keeps the market inference', () {
      final plan = _plan(null);
      expect(plan.terms, isNull);
      final inr = plan.termsOr('INR');
      expect(inr.currency, 'INR');
      expect(inr.billing, HostMembershipBilling.subscription);
      final npr = plan.termsOr('NPR');
      expect(npr.currency, 'NPR');
      expect(npr.isPrepaid, isTrue);
      expect(npr.provider, isNull);
    });

    test('terms this app cannot read parse as absent and never throw', () {
      final unreadable = <String, Object?>{
        'unknown provider': {..._khalti, 'provider': 'someNewWallet'},
        'unknown billing': {..._khalti, 'billing': 'installments'},
        'lowercase currency': {..._khalti, 'currency': 'npr'},
        'long currency': {..._khalti, 'currency': 'NPRX'},
        'number currency': {..._khalti, 'currency': 524},
        'missing provider': {'currency': 'NPR', 'billing': 'prepaid'},
        'missing billing': {'currency': 'NPR', 'provider': 'khalti'},
        'missing currency': {'billing': 'prepaid', 'provider': 'khalti'},
        'null provider': {..._khalti, 'provider': null},
        'number billing': {..._khalti, 'billing': 1},
        'string': 'prepaid',
        'list': [_khalti],
        'number': 7,
        'empty map': <String, Object?>{},
      };
      for (final MapEntry(key: label, value: terms) in unreadable.entries) {
        final plan = _plan(terms);
        expect(plan.terms, isNull, reason: label);
        expect(plan.termsOr('NPR').provider, isNull, reason: label);
      }
      expect(HostMembershipPlanTerms.tryFromMap(null), isNull);
    });

    test('reads Razorpay subscription terms', () {
      final terms = _plan(_razorpay).terms!;
      expect(terms.currency, 'INR');
      expect(terms.billing, HostMembershipBilling.subscription);
      expect(terms.provider, CatalogPaymentProvider.razorpay);
    });
  });

  group('Plan sheet', () {
    testWidgets('a plan with Khalti prepaid NPR terms names Khalti and '
        'prices in NPR', (tester) async {
      await _pumpPlanSheet(tester, terms: _khalti, currency: 'NPR');
      expect(find.text('Join for Rs 499/mo'), findsOneWidget);
      expect(find.text(_l10n.membershipsJoinPrepaidNote), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);

      await _startJoin(tester);
      expect(find.text('Finish paying on Khalti'), findsOneWidget);
      expect(
        find.text('Pay for your membership on Khalti, then come back here.'),
        findsOneWidget,
      );
      expect(find.text('Open Khalti again'), findsOneWidget);
      expect(find.textContaining('the payment page'), findsNothing);
      expect(find.textContaining('Razorpay'), findsNothing);
      expect(find.textContaining('mandate'), findsNothing);
    });

    testWidgets('the plan terms win over the market currency', (tester) async {
      await _pumpPlanSheet(tester, terms: _khalti, currency: 'INR');
      expect(find.text('Join for Rs 499/mo'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
      await _startJoin(tester);
      expect(find.text('Finish paying on Khalti'), findsOneWidget);
    });

    testWidgets('an NPR plan without terms keeps the neutral market copy', (
      tester,
    ) async {
      await _pumpPlanSheet(tester, terms: null, currency: 'NPR');
      expect(find.text('Join for Rs 499/mo'), findsOneWidget);
      await _startJoin(tester);
      expect(find.text('Finish paying on the payment page'), findsOneWidget);
      expect(find.text('Open the payment page again'), findsOneWidget);
      expect(find.textContaining('Khalti'), findsNothing);
    });

    testWidgets('unreadable terms fall back to the market copy', (
      tester,
    ) async {
      await _pumpPlanSheet(
        tester,
        terms: {..._khalti, 'provider': 'someNewWallet'},
        currency: 'NPR',
      );
      expect(find.text('Join for Rs 499/mo'), findsOneWidget);
      await _startJoin(tester);
      expect(find.text('Finish paying on the payment page'), findsOneWidget);
      expect(find.textContaining('Khalti'), findsNothing);
    });

    testWidgets('the plan row prices in the plan terms currency', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: HostMembershipPlansList(
              plans: [_plan(_khalti)],
              currentMembership: null,
              currency: 'INR',
              onOpenPlan: (_) {},
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Rs 499/mo'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
    });

    for (final terms in [_razorpay, null]) {
      testWidgets('a Razorpay subscription plan keeps its mandate copy '
          '(${terms == null ? 'market terms' : 'plan terms'})', (tester) async {
        await _pumpPlanSheet(tester, terms: terms, currency: 'INR');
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

        await _startJoin(tester);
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
    }
  });
}
