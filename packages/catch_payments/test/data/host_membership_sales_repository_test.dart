import 'package:catch_payments/data/host_membership_sales_repository.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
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
