import 'package:catch_payments/data/organizer_refunds_repository.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

const _callable = 'manageOrganizerRefunds';
const _ticket = 'pp_0123456789abcdef0123456789abcdef';
const _offer = 'ep_fedcba9876543210fedcba9876543210';

Map<String, Object?> _response(
  List<Map<String, Object?>> refunds, {
  String? confirmedStatus,
}) => {'refunds': refunds, 'confirmedStatus': confirmedStatus};

Map<String, Object?> _refund({
  String source = 'publicEvent',
  String paymentId = _ticket,
  int amountMinor = 150000,
  String currency = 'NPR',
  int dueSinceMillis = 1793836800000,
}) => {
  'source': source,
  'paymentId': paymentId,
  'amountMinor': amountMinor,
  'currency': currency,
  'dueSinceMillis': dueSinceMillis,
};

void _expectValid(String schemaName, Object? value) {
  final result = JsonSchema.create(contractSchema(schemaName)).validate(value);
  expect(
    result.isValid,
    isTrue,
    reason: '$schemaName rejected $value: ${result.errors}',
  );
}

void main() {
  late TestFirebaseFunctions functions;
  late OrganizerRefundsRepository repository;

  setUp(() {
    functions = TestFirebaseFunctions();
    repository = OrganizerRefundsRepository(functions: functions);
  });

  TestHttpsCallable callable() =>
      functions.httpsCallable(_callable) as TestHttpsCallable;

  final ticket = OrganizerRefund(
    source: OrganizerRefundSource.publicEvent,
    paymentId: _ticket,
    amountMinor: 150000,
    currency: 'NPR',
    dueSince: DateTime.fromMillisecondsSinceEpoch(1793836800000, isUtc: true),
  );

  test('list and confirm send exactly the payloads the contract allows, and '
      'read the refunds still to make', () async {
    final remaining = _response([
      _refund(
        source: 'offer',
        paymentId: _offer,
        amountMinor: 49900,
        currency: 'USD',
      ),
    ], confirmedStatus: 'refunded');
    _expectValid('ManageOrganizerRefundsCallableResponse', remaining);
    callable().resultData = _response([_refund()]);

    final listed = await repository.list(organizerId: 'org_test');
    expect(listed, [ticket]);

    callable().resultData = remaining;
    final left = await repository.confirm(
      organizerId: 'org_test',
      refund: listed.single,
    );

    expect(callable().calls, [
      {
        'organizerId': 'org_test',
        'action': 'list',
        'source': null,
        'paymentId': null,
      },
      {
        'organizerId': 'org_test',
        'action': 'confirm',
        'source': 'publicEvent',
        'paymentId': _ticket,
      },
    ]);
    for (final payload in callable().calls) {
      _expectValid('ManageOrganizerRefundsCallablePayload', payload);
    }
    expect(left, [
      OrganizerRefund(
        source: OrganizerRefundSource.offer,
        paymentId: _offer,
        amountMinor: 49900,
        currency: 'USD',
        dueSince: ticket.dueSince,
      ),
    ]);
  });

  test('reads every source the contract names', () {
    final response = _response([
      _refund(),
      _refund(source: 'offer', paymentId: _offer),
      _refund(source: 'form', paymentId: 'fp_${'a' * 32}'),
    ]);
    _expectValid('ManageOrganizerRefundsCallableResponse', response);
    final parsed = organizerRefundsFromCallableData(response);
    expect(parsed.refunds.map((refund) => refund.source), [
      OrganizerRefundSource.publicEvent,
      OrganizerRefundSource.offer,
      OrganizerRefundSource.form,
    ]);
    expect(parsed.confirmedStatus, isNull);
  });

  test(
    'names come through, and an older server that sends none still reads',
    () {
      final named = _response([
        {..._refund(), 'guestName': 'Asha Verma', 'itemName': null},
      ]);
      _expectValid('ManageOrganizerRefundsCallableResponse', named);
      final refund = organizerRefundsFromCallableData(named).refunds.single;
      expect(refund.guestName, 'Asha Verma');
      expect(refund.itemName, isNull);
      final bare = organizerRefundsFromCallableData(_response([_refund()]));
      expect(bare.refunds.single.guestName, isNull);
      expect(
        () => organizerRefundsFromCallableData(
          _response([
            {..._refund(), 'guestName': ''},
          ]),
        ),
        throwsFormatException,
      );
    },
  );

  test('a refund no longer waiting becomes a domain error', () async {
    callable().error = TestFirebaseFunctionsException(
      code: 'failed-precondition',
      message: 'This payment is not waiting for a refund you make yourself.',
    );
    await expectLater(
      repository.confirm(organizerId: 'org_test', refund: ticket),
      throwsA(
        isA<OrganizerRefundNotPendingException>().having(
          (error) => error.paymentId,
          'paymentId',
          _ticket,
        ),
      ),
    );
  });

  test('a manager is refused as a backend error', () async {
    callable().error = TestFirebaseFunctionsException(
      code: 'permission-denied',
      message: "Only the organizer's owner can manage its refunds.",
    );
    await expectLater(
      repository.list(organizerId: 'org_test'),
      throwsA(isA<AppException>()),
    );
  });

  test('rejects a response the contract does not allow', () {
    final invalid = <Object?>[
      null,
      const <String, Object?>{},
      {'refunds': <Object?>[]},
      _response([], confirmedStatus: ''),
      _response([_refund(source: 'membership')]),
      _response([_refund(paymentId: 'pp_short')]),
      _response([_refund(amountMinor: 0)]),
      _response([_refund(currency: 'npr')]),
      _response([_refund(dueSinceMillis: -1)]),
    ];
    final schema = JsonSchema.create(
      contractSchema('ManageOrganizerRefundsCallableResponse'),
    );
    for (final data in invalid) {
      expect(schema.validate(data).isValid, isFalse, reason: '$data');
      expect(
        () => organizerRefundsFromCallableData(data),
        throwsFormatException,
        reason: '$data',
      );
    }
  });

  test('days due never go below zero', () {
    expect(ticket.daysDueAt(ticket.dueSince), 0);
    expect(
      ticket.daysDueAt(ticket.dueSince.subtract(const Duration(hours: 3))),
      0,
    );
    expect(ticket.daysDueAt(ticket.dueSince.add(const Duration(days: 3))), 3);
  });
}
