import 'package:catch_host_app/organizer/payments_body.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/host_preview.dart';

const _path = '[P1 product surfaces]/Host/Organiser/Payments';

HostOrganizerBill _bill(HostOrganizerBillStatus status) => HostOrganizerBill(
  billId: 'bill-1',
  month: DateTime(2026, 11),
  status: status,
  paymentCount: 42,
  eventCount: 3,
  grossMinor: 8400000,
  refundedMinor: 0,
  providerFeeMinor: 168000,
  commissionMinor: 420000,
  capMinor: 1000000,
  capped: false,
  trialWaivedMinor: 0,
  gstRegistered: false,
  gstMinor: 0,
  totalMinor: 420000,
  invoiceNumber: 'INV-0042',
  dueAt: DateTime(2026, 12, 15),
  paymentUrl: null,
  paidAt: null,
  paidMinor: null,
);

Widget _card(HostOrganizerBill? bill, {DateTime? now}) => hostPreview(
  OrganizerBillCard(
    bill: bill,
    currencyCode: 'INR',
    now: now ?? DateTime(2026, 12, 3),
  ),
);

@widgetbook.UseCase(name: 'No bill yet', type: OrganizerBillCard, path: _path)
Widget billCardNone(BuildContext context) => _card(null);

@widgetbook.UseCase(name: 'Due', type: OrganizerBillCard, path: _path)
Widget billCardDue(BuildContext context) =>
    _card(_bill(HostOrganizerBillStatus.sent));

@widgetbook.UseCase(name: 'Overdue', type: OrganizerBillCard, path: _path)
Widget billCardOverdue(BuildContext context) =>
    _card(_bill(HostOrganizerBillStatus.sent), now: DateTime(2026, 12, 20));

@widgetbook.UseCase(name: 'Paid', type: OrganizerBillCard, path: _path)
Widget billCardPaid(BuildContext context) =>
    _card(_bill(HostOrganizerBillStatus.paid));
