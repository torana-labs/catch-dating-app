import 'package:catch_payments/data/door_payment_repository.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'staff_door_payment_controller.g.dart';

@riverpod
StaffDoorPaymentController staffDoorPaymentController(
  Ref ref,
  String programId,
  String functionId,
) => StaffDoorPaymentController(
  ref.watch(doorPaymentRepositoryProvider),
  programId: programId,
  functionId: functionId,
);

/// Records what guests paid at one function's door. Unlike check-ins it does
/// not use the operations outbox: the sheet stays open until the server
/// answers.
class StaffDoorPaymentController {
  const StaffDoorPaymentController(
    this._payments, {
    required this.programId,
    required this.functionId,
  });

  final DoorPaymentRepository _payments;
  final String programId;
  final String functionId;

  /// Sending the same [clientOperationId] again records it once.
  Future<DoorPaymentReceipt> record({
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
