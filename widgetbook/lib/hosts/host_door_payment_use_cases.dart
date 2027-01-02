import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_guest_sheet.dart';
import 'package:catch_host_app/door/door_payment_payee_section.dart';
import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_host_app/events/widgets/host_failure_banner.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/host_preview.dart';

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
  guestName: 'Tara Menon',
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
      guestName: 'Dev Patel',
      paidMinor: 50000,
      currency: 'NPR',
      onRecord: _record,
    );

@widgetbook.UseCase(
  name: 'Where to pay, with a code for the amount',
  type: DoorPaymentPayeeSection,
  path: _path,
)
Widget doorPaymentPayeeSectionUseCase(BuildContext context) =>
    const CatchPageBody.screen(
      child: DoorPaymentPayeeSection(
        payee: DoorPayee(
          rail: CatalogTransferRail.upi,
          payee: 'riverside@okbank',
          payeeName: 'Riverside Runners',
          note: 'Harbor run',
        ),
        currency: 'INR',
        amountMinor: 50000,
      ),
    );

@widgetbook.UseCase(
  name: 'Where to pay, with the host’s own QR',
  type: DoorPaymentPayeeSection,
  path: _path,
)
Widget doorPaymentPayeeSectionOwnQrUseCase(BuildContext context) => hostPreview(
  CatchPageBody.screen(
    child: DoorPaymentPayeeSection(
      payee: DoorPayee(
        rail: CatalogTransferRail.nepalQr,
        payee: CatalogTransferRail.nepalQr.payeeExample!,
        payeeName: 'Riverside Runners',
        note: 'Harbor run',
      ),
      currency: 'NPR',
      amountMinor: 50000,
    ),
  ),
);

@widgetbook.UseCase(
  name: 'A guest who is in',
  type: DoorGuestSheet,
  path: _path,
)
Widget doorGuestSheetUseCase(BuildContext context) => DoorGuestSheet(
  guest: HostDoorGuest(
    attendeeId: 'dev',
    name: 'Dev Patel',
    status: HostDoorGuestStatus.checkedIn,
    checkedInAt: DateTime(2026, 10, 27, 19, 30),
    paidMinor: 99800,
    paidCurrency: 'INR',
    partySize: 2,
  ),
  mayPay: true,
);

@widgetbook.UseCase(
  name: 'A check-in that failed, away from the guest',
  type: HostFailureBanner,
  path: _path,
)
Widget hostFailureBannerUseCase(BuildContext context) =>
    const CatchPageBody.screen(
      child: HostFailureBanner(error: 'preview', name: 'Dev Patel'),
    );
