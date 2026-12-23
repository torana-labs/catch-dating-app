import 'package:catch_payments/data/door_payment_repository.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'door_payment_controller.g.dart';

@riverpod
DoorPaymentController doorPaymentController(Ref ref) =>
    DoorPaymentController(ref.watch(doorPaymentRepositoryProvider));

/// Records what guests paid at an event's or a program function's door.
/// Unlike check-ins it uses no outbox: the sheet stays open until the server
/// answers, and sending the same `clientOperationId` again records it once.
class DoorPaymentController {
  const DoorPaymentController(this._payments);

  final DoorPaymentRepository _payments;

  Future<DoorPaymentReceipt> recordForEvent({
    required String eventId,
    required String attendeeId,
    required DoorPaymentEntry entry,
    required String clientOperationId,
  }) => _payments.recordForEvent(
    eventId: eventId,
    attendeeId: attendeeId,
    entry: entry,
    clientOperationId: clientOperationId,
  );

  Future<DoorPaymentReceipt> recordForProgram({
    required String programId,
    required String functionId,
    required String guestId,
    required DoorPaymentEntry entry,
    required String clientOperationId,
  }) => _payments.recordForProgram(
    programId: programId,
    functionId: functionId,
    guestId: guestId,
    entry: entry,
    clientOperationId: clientOperationId,
  );
}
