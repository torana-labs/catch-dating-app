import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[P1 product surfaces]/Host/Door';

Future<DoorPaymentReceipt> _record(DoorPaymentEntry entry) async =>
    const DoorPaymentReceipt(
      paymentId: 'preview',
      alreadyRecorded: false,
      referenceLooksRight: true,
    );

@widgetbook.UseCase(
  name: 'A walk-in who has not paid',
  type: DoorPaymentSheet,
  path: _path,
)
Widget doorPaymentSheetUseCase(BuildContext context) => const DoorPaymentSheet(
  guest: HostDoorGuest(
    attendeeId: 'tm',
    name: 'Tara Menon',
    status: HostDoorGuestStatus.arriving,
  ),
  currency: 'NPR',
  suggestedMinor: 50000,
  onRecord: _record,
);

@widgetbook.UseCase(
  name: 'A guest with a payment',
  type: DoorPaymentSheet,
  path: _path,
)
Widget doorPaymentSheetPaidUseCase(BuildContext context) =>
    const DoorPaymentSheet(
      guest: HostDoorGuest(
        attendeeId: 'dp',
        name: 'Dev Patel',
        status: HostDoorGuestStatus.checkedIn,
        paidMinor: 50000,
        paidCurrency: 'NPR',
      ),
      currency: 'NPR',
      onRecord: _record,
    );
