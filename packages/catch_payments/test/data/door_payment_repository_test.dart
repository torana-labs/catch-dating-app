import 'package:catch_payments/data/door_payment_repository.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

void _expectValid(String schemaName, Object? value) {
  final result = JsonSchema.create(contractSchema(schemaName)).validate(value);
  expect(result.isValid, isTrue, reason: '$value: ${result.errors}');
}

const _cash = DoorPaymentEntry(
  method: DoorPaymentMethod.cash,
  amountMinor: 50000,
  currency: 'NPR',
);

void main() {
  late TestHttpsCallable callable;
  late DoorPaymentRepository repository;

  late TestFirebaseFunctions functions;

  setUp(() {
    functions = TestFirebaseFunctions();
    repository = DoorPaymentRepository(functions: functions);
    callable =
        functions.httpsCallable('recordEventDoorPayment') as TestHttpsCallable;
    callable.resultData = {
      'paymentId': 'ap_${'a' * 32}',
      'alreadyRecorded': false,
      'referenceLooksRight': true,
    };
  });

  Future<DoorPaymentReceipt> record(DoorPaymentEntry entry) =>
      repository.recordForEvent(
        eventId: 'event-1',
        attendeeId: 'attendee-1',
        entry: entry,
        clientOperationId: 'door_1234_abcd',
      );

  test('cash and a transfer send payloads the contract allows, and leave the '
      'transfer method to the server', () async {
    await record(_cash);
    callable.resultData = {
      'paymentId': 'ap_${'b' * 32}',
      'alreadyRecorded': true,
      'referenceLooksRight': false,
    };
    final receipt = await record(
      const DoorPaymentEntry(
        method: DoorPaymentMethod.localTransfer,
        amountMinor: 50000,
        currency: 'NPR',
        reference: 'TX-1029',
        note: 'Paid for two',
      ),
    );

    expect(callable.calls, hasLength(2));
    for (final payload in callable.calls) {
      _expectValid('RecordEventDoorPaymentCallablePayload', payload);
      expect((payload! as Map)['rail'], isNull);
    }
    expect((callable.calls.first! as Map)['method'], 'cash');
    expect((callable.calls.last! as Map)['reference'], 'TX-1029');
    expect(receipt.alreadyRecorded, isTrue);
    expect(receipt.referenceLooksRight, isFalse);
  });

  test('a program door payment sends a payload its contract allows', () async {
    final program =
        functions.httpsCallable('recordProgramDoorPayment')
            as TestHttpsCallable;
    program.resultData = callable.resultData;
    await repository.recordForProgram(
      programId: 'program-1',
      functionId: 'function-1',
      guestId: 'guest-1',
      entry: _cash,
      clientOperationId: 'door_1234_abcd',
    );
    _expectValid(
      'RecordProgramDoorPaymentCallablePayload',
      program.calls.single,
    );
    expect((program.calls.single! as Map)['guestId'], 'guest-1');
  });

  test('only the refusal about different details reads as already '
      'recorded', () async {
    callable.error = TestFirebaseFunctionsException(
      code: 'failed-precondition',
      message: 'This payment was already recorded with different details.',
      details: const {'reason': 'recordedDifferently'},
    );
    await expectLater(
      record(_cash),
      throwsA(isA<DoorPaymentAlreadyRecordedException>()),
    );

    callable.error = TestFirebaseFunctionsException(
      code: 'failed-precondition',
      message: 'Event staff access is invalid.',
    );
    await expectLater(
      record(_cash),
      throwsA(isNot(isA<DoorPaymentAlreadyRecordedException>())),
    );
  });

  test('an answer of another shape is refused', () {
    expect(
      () => doorPaymentReceiptFromCallableData({'paymentId': 'ap_1'}),
      throwsFormatException,
    );
  });
}
