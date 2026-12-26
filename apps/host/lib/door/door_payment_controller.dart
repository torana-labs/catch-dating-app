import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_payments/data/door_payment_repository.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'door_payment_controller.g.dart';

/// Where a guest at an [organizerId] event priced in [currency] sends a
/// transfer, from the organizer's event defaults; null while that is being
/// read, when none is saved or on, or when it is for another currency. Only
/// managers may read those defaults, so only their door asks.
@riverpod
DoorPayee? doorPayee(
  Ref ref, {
  required String organizerId,
  required String currency,
  required String eventName,
}) {
  final rail = onlyTransferRailForCurrency(currency);
  if (rail?.payeeLabel == null) return null;
  final transfer = catchAsyncStateFromAsyncValue(
    ref.watch(managerEventSetupDefaultsViewProvider(organizerId)),
  ).value?.collectionMethods.localTransfer;
  final payee = transfer?.payee;
  if (transfer == null ||
      !transfer.enabled ||
      transfer.rail != rail!.name ||
      payee == null) {
    return null;
  }
  final organizer = catchAsyncStateFromAsyncValue(
    ref.watch(watchOrganizerProvider(organizerId)),
  ).value;
  return DoorPayee(
    rail: rail,
    payee: payee,
    payeeName: organizer?.name ?? payee,
    note: eventName,
  );
}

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
