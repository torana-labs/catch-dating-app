import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        RecordEventDoorPaymentCallableRequest,
        RecordProgramDoorPaymentCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'door_payment_repository.g.dart';

const _eventCallable = 'recordEventDoorPayment';
const _programCallable = 'recordProgramDoorPayment';

@riverpod
DoorPaymentRepository doorPaymentRepository(Ref ref) =>
    DoorPaymentRepository(functions: ref.watch(firebaseFunctionsProvider));

/// Records cash or a transfer staff took at a door (#2986).
class DoorPaymentRepository {
  const DoorPaymentRepository({required this._functions});

  final FirebaseFunctions _functions;

  /// Records [entry] for one guest at an event's door. Sending it again with
  /// the same [clientOperationId] records it once. The entry names no
  /// transfer method: the server uses the organizer's own.
  ///
  /// Throws [DoorPaymentAlreadyRecordedException] when that id was already
  /// used for different details.
  Future<DoorPaymentReceipt> recordForEvent({
    required String eventId,
    required String attendeeId,
    required DoorPaymentEntry entry,
    required String clientOperationId,
  }) => _record(
    _eventCallable,
    RecordEventDoorPaymentCallableRequest(
      eventId: eventId,
      attendeeId: attendeeId,
      method: entry.method.name,
      rail: null,
      reference: entry.reference,
      amountMinor: entry.amountMinor,
      currency: entry.currency,
      note: entry.note,
      clientOperationId: clientOperationId,
    ).toJson(),
  );

  /// Records [entry] for one guest at a program function's door, on the same
  /// terms as [recordForEvent].
  Future<DoorPaymentReceipt> recordForProgram({
    required String programId,
    required String functionId,
    required String guestId,
    required DoorPaymentEntry entry,
    required String clientOperationId,
  }) => _record(
    _programCallable,
    RecordProgramDoorPaymentCallableRequest(
      programId: programId,
      functionId: functionId,
      guestId: guestId,
      method: entry.method.name,
      rail: null,
      reference: entry.reference,
      amountMinor: entry.amountMinor,
      currency: entry.currency,
      note: entry.note,
      clientOperationId: clientOperationId,
    ).toJson(),
  );

  Future<DoorPaymentReceipt> _record(
    String callable,
    Map<String, Object?> payload,
  ) async {
    try {
      return await withBackendErrorContext(
        () async {
          final result = await _functions
              .httpsCallable(callable)
              .call<Object?>(payload);
          return doorPaymentReceiptFromCallableData(result.data);
        },
        context: BackendErrorContext(
          service: BackendService.functions,
          action: 'record door payment',
          resource: callable,
        ),
        mapper: mapMissingCallableAsUnavailable,
      );
    } catch (error) {
      final details = backendCallableErrorDetails(
        error,
        code: 'failed-precondition',
      );
      if (details?['reason'] == 'recordedDifferently') {
        throw const DoorPaymentAlreadyRecordedException();
      }
      rethrow;
    }
  }
}

/// Parses a door payment answer, rejecting any other shape.
DoorPaymentReceipt doorPaymentReceiptFromCallableData(Object? data) =>
    switch (data) {
      {
        'paymentId': final String paymentId,
        'alreadyRecorded': final bool alreadyRecorded,
        'referenceLooksRight': final bool referenceLooksRight,
      }
          when paymentId.isNotEmpty =>
        DoorPaymentReceipt(
          paymentId: paymentId,
          alreadyRecorded: alreadyRecorded,
          referenceLooksRight: referenceLooksRight,
        ),
      _ => throw const FormatException('Invalid door payment response.'),
    };
