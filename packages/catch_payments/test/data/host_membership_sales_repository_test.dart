import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

const _callable = 'getHostMembershipSales';
const _month = HostSalesMonth(2026, 12);

Map<String, Object?> _answer({
  String organizerId = 'org-1',
  String month = '2026-12',
  Object? paidMinor = 99800,
}) => {
  'organizerId': organizerId,
  'month': month,
  'totals': [
    {
      'currency': 'INR',
      'chargeCount': 2,
      'paidMinor': paidMinor,
      'receivedMinor': 89820,
    },
  ],
};

class _LocalSales implements HostSalesRepository {
  @override
  Future<HostSalesSummary> summary({
    required String organizerId,
    required HostSalesMonth month,
  }) async => HostSalesSummary(
    month: month,
    paymentCount: 1,
    placeCount: 1,
    amountMinor: 123,
    refundedMinor: 0,
    providerFeeMinor: 0,
  );

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _expectValid(String schemaName, Object? value) {
  final result = JsonSchema.create(contractSchema(schemaName)).validate(value);
  expect(result.isValid, isTrue, reason: '${result.errors}');
}

List<HostMembershipSales> _parse(Object? data) =>
    hostMembershipSalesFromCallableData(
      data,
      organizerId: 'org-1',
      month: _month,
    );

void main() {
  test('asks for one month and reads its totals, both in contract', () async {
    final functions = TestFirebaseFunctions();
    final callable = functions.httpsCallable(_callable) as TestHttpsCallable
      ..resultData = _answer();
    _expectValid('GetHostMembershipSalesCallableResponse', _answer());

    final totals = await HostMembershipSalesRepository(
      functions: functions,
    ).month(organizerId: 'org-1', month: _month);

    _expectValid(
      'GetHostMembershipSalesCallablePayload',
      callable.calls.single,
    );
    expect(callable.calls.single, {'organizerId': 'org-1', 'month': '2026-12'});
    expect(totals, const [
      HostMembershipSales(
        month: _month,
        currency: 'INR',
        paymentCount: 2,
        paidMinor: 99800,
        receivedMinor: 89820,
      ),
    ]);
  });

  test('keeps the sales of two currencies apart, and has none from a server '
      'that does not send them', () {
    HostSalesSummary? sales(Object? data) =>
        hostSalesFromCallableData(data, organizerId: 'org-1', month: _month);
    Map<String, Object?> total(String currency, int amount) => {
      'currency': currency,
      'paymentCount': 1,
      'placeCount': 2,
      'amountMinor': amount,
      'refundedMinor': 100,
      'providerFeeMinor': 10,
    };
    expect(sales(_answer()), isNull);
    final one = sales({
      ..._answer(),
      'sales': [total('NPR', 5000)],
    })!;
    expect(one.currencies, ['NPR']);
    expect(one.netMinor, 4890);
    expect(one.inCurrency('INR').amountMinor, 0);

    final answer = {
      ..._answer(),
      'sales': [total('INR', 7000), total('NPR', 5000)],
    };
    final both = sales(answer)!;
    expect(both.amountMinor, 0);
    expect(both.paymentCount, 2);
    expect(both.currencies, ['INR', 'NPR']);
    expect(both.inCurrency('INR').amountMinor, 7000);
    expect(both.inCurrency('NPR').amountMinor, 5000);
    for (final broken in [
      {..._answer(), 'sales': 'lots'},
      {..._answer(month: '2026-11'), 'sales': <Object?>[]},
    ]) {
      expect(() => sales(broken), throwsFormatException);
    }
  });

  test('a month falls back to adding up the sales themselves', () async {
    Future<HostSalesSummary> read(Object? answer) {
      final functions = TestFirebaseFunctions();
      (functions.httpsCallable(_callable) as TestHttpsCallable).resultData =
          answer;
      final container = ProviderContainer(
        overrides: [
          hostMembershipSalesRepositoryProvider.overrideWithValue(
            HostMembershipSalesRepository(functions: functions),
          ),
          hostSalesRepositoryProvider.overrideWithValue(_LocalSales()),
        ],
      );
      addTearDown(container.dispose);
      return container.read(
        hostSalesSummaryProvider(organizerId: 'org-1', month: _month).future,
      );
    }

    // An older server, and one that can't read the membership payments.
    expect((await read(_answer())).amountMinor, 123);
    expect((await read(null)).amountMinor, 123);
    expect((await read({..._answer(), 'sales': <Object?>[]})).amountMinor, 0);
  });

  test('refuses another organizer, another month or a broken total', () {
    for (final data in [
      _answer(organizerId: 'org-2'),
      _answer(month: '2026-11'),
      _answer(paidMinor: 'lots'),
      _answer(paidMinor: -1),
      null,
    ]) {
      expect(() => _parse(data), throwsFormatException);
    }
  });
}
