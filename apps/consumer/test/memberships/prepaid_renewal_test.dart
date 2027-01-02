import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_consumer_app/memberships/my_memberships_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_payments/domain/host_membership.dart';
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

const _paymentPage = 'https://pay.example.test/epayment/abc';

/// A prepaid membership whose period ends at [periodEnd].
Map<String, Object?> _prepaidMap({
  required DateTime periodEnd,
  String status = 'active',
  String atPeriodEnd = 'remind',
  String interval = 'monthly',
  bool cancelAtPeriodEnd = false,
  Map<String, Object?>? pause,
}) => {
  ...membershipMap(
    status: status,
    pause: pause,
    cancelAtPeriodEnd: cancelAtPeriodEnd,
    prepaidAtPeriodEnd: atPeriodEnd,
  ),
  'interval': interval,
  'currency': 'NPR',
  'currentPeriodEndMillis': periodEnd.millisecondsSinceEpoch,
};

HostMembership _prepaid({
  required DateTime periodEnd,
  String status = 'active',
  String atPeriodEnd = 'remind',
  String interval = 'monthly',
  bool cancelAtPeriodEnd = false,
  Map<String, Object?>? pause,
}) => HostMembership.fromMap(
  testMembershipId,
  _prepaidMap(
    periodEnd: periodEnd,
    status: status,
    atPeriodEnd: atPeriodEnd,
    interval: interval,
    cancelAtPeriodEnd: cancelAtPeriodEnd,
    pause: pause,
  ),
);

const _anotherId = 'another-membership';
const _renewKey = ValueKey('host-membership-renew-$testMembershipId');
const _checkKey = ValueKey('host-membership-renew-check-$testMembershipId');
const _opensKey = ValueKey('host-membership-renew-opens-$testMembershipId');
const _pendingKey = ValueKey('host-membership-renew-pending-$testMembershipId');

Widget _wrap(Widget child, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

/// Answers `manageHostMembershipCheckout` like the server: [prepare] for a
/// prepare, [refresh] for a refresh; each records its payload.
class _Functions extends Fake implements FirebaseFunctions {
  _Functions({required this.prepare, this.refresh});

  final Object? Function() prepare;
  final Object? Function()? refresh;
  final payloads = <Map<Object?, Object?>>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    if (name == 'manageMyHostMembership') return _Refusing();
    expect(name, 'manageHostMembershipCheckout');
    return _Callable(this);
  }
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this._functions);

  final _Functions _functions;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    final payload = parameters as Map<Object?, Object?>;
    _functions.payloads.add(payload);
    final answer = payload['action'] == 'prepare'
        ? _functions.prepare()
        : _functions.refresh!();
    return _Result<T>(answer as T);
  }
}

/// Refuses every pause, resume and cancel.
class _Refusing extends Fake implements HttpsCallable {
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      throw FirebaseFunctionsException(code: 'internal', message: 'refused');
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}

Map<String, Object?> _checkout(String state) => {
  'checkoutId': 'hmc_RenewRenewRenewRenew',
  'state': state,
  'authorizationUrl': state == 'open' ? _paymentPage : null,
  'expiresAtMillis': DateTime.now()
      .add(const Duration(minutes: 30))
      .millisecondsSinceEpoch,
  'membershipId': state == 'authorized' ? testMembershipId : null,
  'membershipStatus': state == 'authorized' ? 'active' : null,
};

void main() {
  group('HostMembership.renewalAt', () {
    test('opens the lead before the period ends, by interval', () {
      final monthlyEnd = testNow.add(const Duration(days: 4));
      final monthly = _prepaid(periodEnd: monthlyEnd);
      expect(
        monthly.prepaidRenewalOpensAt?.millisecondsSinceEpoch,
        monthlyEnd.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
      );
      expect(monthly.renewalAt(testNow), HostMembershipRenewal.upcoming);
      expect(
        _prepaid(
          periodEnd: testNow.add(const Duration(days: 3)),
        ).renewalAt(testNow),
        HostMembershipRenewal.open,
      );
      expect(
        _prepaid(
          periodEnd: testNow.add(const Duration(days: 6)),
          interval: 'annual',
        ).renewalAt(testNow),
        HostMembershipRenewal.open,
      );
      expect(
        _prepaid(
          periodEnd: testNow.add(const Duration(days: 8)),
          interval: 'annual',
        ).renewalAt(testNow),
        HostMembershipRenewal.upcoming,
      );
    });

    test('a past-due or member-paused member renews', () {
      final ended = testNow.subtract(const Duration(days: 1));
      expect(
        _prepaid(periodEnd: ended, status: 'past_due').renewalAt(testNow),
        HostMembershipRenewal.open,
      );
      expect(
        _prepaid(
          periodEnd: ended,
          status: 'paused',
          pause: {'initiator': 'member', 'pausedAtMillis': 1},
        ).renewalAt(testNow),
        HostMembershipRenewal.open,
      );
    });

    test('offers none for a pending cancel or pause, a host pause, a '
        'subscription or an ended membership', () {
      final soon = testNow.add(const Duration(days: 1));
      final ended = testNow.subtract(const Duration(days: 1));
      for (final membership in [
        _prepaid(
          periodEnd: soon,
          status: 'canceling',
          cancelAtPeriodEnd: true,
          atPeriodEnd: 'expire',
        ),
        _prepaid(periodEnd: soon, atPeriodEnd: 'pause'),
        _prepaid(
          periodEnd: ended,
          status: 'paused',
          pause: {'initiator': 'host', 'pausedAtMillis': 1},
        ),
        _prepaid(periodEnd: ended, status: 'expired'),
        testMembership(),
        testMembership(status: 'past_due'),
      ]) {
        expect(membership.renewalAt(testNow), HostMembershipRenewal.none);
      }
    });
  });

  group('MyMembershipsList renewal', () {
    Future<List<MembershipRenewalStep>> pumpList(
      WidgetTester tester,
      HostMembership membership, {
      MembershipRenewal? renewal,
    }) async {
      final steps = <MembershipRenewalStep>[];
      await tester.pumpWidget(
        _wrap(
          MyMembershipsList(
            data: CatchData.ready(
              MyMembershipsState.from(memberships: [membership]),
            ),
            now: testNow,
            onAction: (_, _) {},
            renewal: renewal,
            onRenewal: (_, step) => steps.add(step),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      return steps;
    }

    testWidgets('inside the window, renew is enabled at its own price', (
      tester,
    ) async {
      final steps = await pumpList(
        tester,
        _prepaid(periodEnd: testNow.add(const Duration(days: 2))),
      );
      final price = EventFormatters.priceInPaise(49900, currencyCode: 'NPR');
      expect(_button(tester, _renewKey).label, 'Renew for $price');
      expect(_button(tester, _renewKey).onPressed, isNotNull);
      expect(find.byKey(_opensKey), findsNothing);
      await tester.tap(find.byKey(_renewKey));
      expect(steps, [MembershipRenewalStep.start]);
    });

    testWidgets('before the window, renew waits with when it opens', (
      tester,
    ) async {
      final end = testNow.add(const Duration(days: 20));
      await pumpList(tester, _prepaid(periodEnd: end));
      expect(_button(tester, _renewKey).onPressed, isNull);
      final opens = EventFormatters.longDate(
        end.subtract(const Duration(days: 3)),
      );
      expect(find.text('You can renew from $opens'), findsOneWidget);
      // Pause and cancel stay offered alongside it.
      expect(
        find.byKey(const ValueKey('host-membership-pause-$testMembershipId')),
        findsOneWidget,
      );
    });

    testWidgets('a past-due member renews, without the mandate retry note', (
      tester,
    ) async {
      final steps = await pumpList(
        tester,
        _prepaid(
          periodEnd: testNow.subtract(const Duration(days: 1)),
          status: 'past_due',
        ),
      );
      expect(find.text('Payment due'), findsOneWidget);
      expect(find.text('Payment didn’t go through'), findsNothing);
      await tester.tap(find.byKey(_renewKey));
      expect(steps, [MembershipRenewalStep.start]);
    });

    testWidgets('no renew with a pending cancel or pause: resume comes first', (
      tester,
    ) async {
      final soon = testNow.add(const Duration(days: 1));
      for (final membership in [
        _prepaid(
          periodEnd: soon,
          status: 'canceling',
          cancelAtPeriodEnd: true,
          atPeriodEnd: 'expire',
        ),
        _prepaid(periodEnd: soon, atPeriodEnd: 'pause'),
      ]) {
        await pumpList(tester, membership);
        expect(find.byKey(_renewKey), findsNothing);
        expect(find.byKey(_opensKey), findsNothing);
        expect(
          find.byKey(
            const ValueKey('host-membership-resume-$testMembershipId'),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('only one payment page is prepared at a time', (tester) async {
      await pumpList(
        tester,
        _prepaid(periodEnd: testNow.add(const Duration(days: 2))),
        renewal: const (
          membershipId: _anotherId,
          checkout: null,
          pending: MembershipRenewalStep.start,
        ),
      );
      expect(_button(tester, _renewKey).onPressed, isNull);
    });

    testWidgets('no renew for a subscription member', (tester) async {
      for (final membership in [
        testMembership(),
        testMembership(status: 'past_due'),
      ]) {
        await pumpList(tester, membership);
        expect(find.byKey(_renewKey), findsNothing);
        expect(find.byKey(_checkKey), findsNothing);
      }
      // The subscription past-due notice is unchanged.
      expect(find.text('Payment didn’t go through'), findsOneWidget);
    });
  });

  group('MyMembershipsBody renewal', () {
    Future<({_Functions functions, List<Uri> opened})> pumpBody(
      WidgetTester tester, {
      required Object? Function() prepare,
      Object? Function()? refresh,
      Map<String, Object?>? another,
      bool Function()? opens,
    }) async {
      final db = FakeFirebaseFirestore();
      await db
          .collection('hostMemberships')
          .doc(testMembershipId)
          .set(
            _prepaidMap(
              periodEnd: DateTime.now().add(const Duration(days: 1)),
              interval: 'annual',
            ),
          );
      if (another != null) {
        await db.collection('hostMemberships').doc(_anotherId).set(another);
      }
      final functions = _Functions(prepare: prepare, refresh: refresh);
      final opened = <Uri>[];
      await tester.pumpWidget(
        _wrap(
          const MyMembershipsBody(uid: 'member-1'),
          overrides: [
            firebaseFirestoreProvider.overrideWithValue(db),
            firebaseFunctionsProvider.overrideWithValue(functions),
            externalLinkControllerProvider.overrideWithValue(
              ExternalLinkController((
                uri, {
                mode = LaunchMode.platformDefault,
              }) async {
                opened.add(uri);
                return opens?.call() ?? true;
              }),
            ),
          ],
        ),
      );
      await pumpFeatureUi(tester);
      return (functions: functions, opened: opened);
    }

    testWidgets('renew prepares its own plan and interval, opens the page, '
        'and clears once paid', (tester) async {
      var paid = false;
      final harness = await pumpBody(
        tester,
        prepare: () => _checkout('open'),
        refresh: () => _checkout(paid ? 'authorized' : 'open'),
      );

      await tester.tap(find.byKey(_renewKey));
      await pumpFeatureUi(tester);
      expect(harness.functions.payloads.single, {
        'action': 'prepare',
        'organizerId': 'organizer-1',
        'planId': testPlanId,
        'interval': 'annual',
      });
      expect(harness.opened, [Uri.parse(_paymentPage)]);
      expect(find.byKey(_pendingKey), findsOneWidget);
      expect(find.byKey(_renewKey), findsNothing);

      // Back from the page before paying: still open.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpFeatureUi(tester);
      expect(harness.functions.payloads.last, {
        'action': 'refresh',
        'checkoutId': 'hmc_RenewRenewRenewRenew',
      });
      expect(find.byKey(_pendingKey), findsOneWidget);

      paid = true;
      await tester.tap(find.byKey(_checkKey));
      await pumpFeatureUi(tester);
      expect(harness.functions.payloads, hasLength(3));
      expect(find.byKey(_pendingKey), findsNothing);
      expect(find.byKey(_checkKey), findsNothing);
    });

    testWidgets('a payment page that does not open again says so', (
      tester,
    ) async {
      var opens = true;
      final harness = await pumpBody(
        tester,
        prepare: () => _checkout('open'),
        opens: () => opens,
      );
      await tester.tap(find.byKey(_renewKey));
      await pumpFeatureUi(tester);
      opens = false;
      final again = find.descendant(
        of: find.byKey(_pendingKey),
        matching: find.textContaining('again'),
      );
      await tester.tap(again.last);
      await pumpFeatureUi(tester);
      expect(harness.opened, hasLength(2));
      const failed = 'The payment page didn’t open. Try again.';
      expect(find.text(failed), findsOneWidget);

      opens = true;
      await tester.tap(again.last);
      await pumpFeatureUi(tester);
      expect(harness.opened, hasLength(3));
      expect(find.text(failed), findsNothing);
    });

    testWidgets('renewing takes down that a pause did not work before', (
      tester,
    ) async {
      await pumpBody(tester, prepare: () => _checkout('open'));
      final pause = find.byKey(
        const ValueKey('host-membership-pause-$testMembershipId'),
      );
      await tester.ensureVisible(pause);
      await tester.tap(pause);
      await pumpFeatureUi(tester);
      await tester.tap(find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Pause membership'),
        ));
      await pumpFeatureUi(tester);
      const failed = 'We couldn’t update your membership';
      expect(find.text(failed), findsOneWidget);

      await tester.tap(find.byKey(_renewKey));
      await pumpFeatureUi(tester);
      expect(find.byKey(_pendingKey), findsOneWidget);
      expect(find.text(failed), findsNothing);
    });

    testWidgets('a server refusal shows an error and opens nothing', (
      tester,
    ) async {
      final harness = await pumpBody(
        tester,
        prepare: () => throw FirebaseFunctionsException(
          code: 'failed-precondition',
          message:
              'Your membership is paid up. You can renew it near the end '
              'of your current period.',
        ),
      );

      await tester.tap(find.byKey(_renewKey));
      await pumpFeatureUi(tester);
      expect(harness.functions.payloads, hasLength(1));
      expect(harness.opened, isEmpty);
      expect(find.byType(CatchNotice), findsOneWidget);
      expect(find.byKey(_pendingKey), findsNothing);
      expect(_button(tester, _renewKey).onPressed, isNotNull);
    });

    testWidgets('a failure stands with the membership it is about', (
      tester,
    ) async {
      await pumpBody(
        tester,
        prepare: () => throw FirebaseFunctionsException(
          code: 'internal',
          message: 'refused',
        ),
        another: _prepaidMap(
          periodEnd: DateTime.now().add(const Duration(days: 1)),
          status: 'canceling',
          cancelAtPeriodEnd: true,
          atPeriodEnd: 'expire',
        ),
      );
      const resume = ValueKey('host-membership-resume-$_anotherId');
      for (final (button, id) in [
        (_renewKey, testMembershipId),
        (resume, _anotherId),
      ]) {
        await tester.ensureVisible(find.byKey(button));
        await tester.tap(find.byKey(button));
        await pumpFeatureUi(tester);
        expect(
          find.descendant(
            of: find.byKey(ValueKey('host-membership-$id')),
            matching: find.byType(CatchNotice),
          ),
          findsOneWidget,
        );
      }
      // The first keeps its own failure while the second has one too.
      expect(find.byType(CatchNotice), findsNWidgets(2));
    });
  });
}

CatchButton _button(WidgetTester tester, Key key) =>
    tester.widget<CatchButton>(find.byKey(key));
