import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/sale_screen.dart';
import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_line_row.dart';
import 'package:catch_host_app/organizer/sales_screen.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_host_app/organizer/sales_title_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'operations/preview.dart';

const _path = '[P1 product surfaces]/Host operations/Sales';

const _december = HostSalesMonth(2026, 12);

HostSale _sale(
  String id,
  String guestName,
  String itemName, {
  int amountMinor = 120000,
  int refundedMinor = 0,
  int placeCount = 2,
  HostSaleStatus status = HostSaleStatus.paid,
  int day = 12,
}) => HostSale(
  paymentId: id,
  purpose: HostSalePurpose.publicEvent,
  capturedAt: DateTime(2026, 12, day, 18, 30),
  currency: 'INR',
  amountMinor: amountMinor,
  refundedMinor: refundedMinor,
  providerFeeMinor: (amountMinor * 236 / 10000).round(),
  netMinor: amountMinor - refundedMinor - (amountMinor * 236 / 10000).round(),
  placeCount: placeCount,
  status: status,
  eventId: 'preview-event',
  itemName: itemName,
  guestName: guestName,
  providerPaymentId: 'pay_preview_$id',
);

final _sales = [
  _sale('1', 'Asha Verma', 'Quiz night at the lantern room'),
  _sale(
    '2',
    'Kabir Rao',
    'Supper club',
    amountMinor: 250000,
    refundedMinor: 125000,
    status: HostSaleStatus.partRefunded,
    day: 10,
  ),
  _sale(
    '3',
    'Meera Iyer',
    'Sunday run and breakfast',
    amountMinor: 60000,
    refundedMinor: 60000,
    placeCount: 1,
    status: HostSaleStatus.refunded,
    day: 7,
  ),
];

HostSalesState _state({HostSalesSummary? summary, HostSalesPage? page}) =>
    HostSalesState(
      currencyCode: 'INR',
      month: _december,
      currentMonth: _december,
      filter: HostSalesFilter.all,
      summary: summary,
      history: [
        for (final (index, month) in _december.trailing(6).indexed)
          summary == null
              ? null
              : HostSalesSummary(
                  month: month,
                  paymentCount: 10 + index * 3,
                  placeCount: 18 + index * 5,
                  amountMinor: 1800000 + index * 450000,
                  refundedMinor: 60000,
                  providerFeeMinor: 42480 + index * 10620,
                ),
      ],
      page: page,
    );

Widget _frame(HostSalesState state) => WidgetbookHostDeviceFrame(
  child: CatchRoot(
    child: Builder(
      builder: (context) => CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.hostSalesTitle,
          back: const CatchTopBarBack(),
        ),
        titleCard: hostSalesTitleCard(context, state: state, onAction: (_) {}),
        body: HostSalesBody(state: state, onAction: (_) {}, onOpenSale: (_) {}),
      ),
    ),
  ),
);

@widgetbook.UseCase(name: 'A month of sales', type: HostSalesBody, path: _path)
Widget hostSalesBodyPreview(BuildContext context) => _frame(
  _state(
    summary: const HostSalesSummary(
      month: _december,
      paymentCount: 25,
      placeCount: 43,
      amountMinor: 4050000,
      refundedMinor: 185000,
      providerFeeMinor: 95580,
    ),
    page: HostSalesPage(sales: _sales, hasMore: true),
  ),
);

@widgetbook.UseCase(name: 'Loading', type: HostSalesBody, path: _path)
Widget hostSalesBodyLoadingPreview(BuildContext context) => _frame(_state());

@widgetbook.UseCase(name: 'Part refunded', type: HostSaleScreen, path: _path)
Widget hostSaleScreenPreview(BuildContext context) => WidgetbookHostDeviceFrame(
  child: HostSaleScreen(sale: _sales[1], currencyCode: 'INR'),
);

@widgetbook.UseCase(name: 'Signed out', type: HostSalesScreen, path: _path)
Widget hostSalesScreenPreview(BuildContext context) => ProviderScope(
  overrides: [uidProvider.overrideWithValue(const AsyncData(null))],
  child: const WidgetbookHostDeviceFrame(
    child: HostSalesScreen(organizerId: 'preview-organizer'),
  ),
);

@widgetbook.UseCase(
  name: 'With and without a note',
  type: HostSalesLineRow,
  path: _path,
)
Widget hostSalesLineRows(BuildContext context) => CatchPageBody.screen(
  child: CatchSection(
    children: [
      HostSalesLineRow('sales', 'Sales', '₹48,000', '12 payments, 24 tickets'),
      HostSalesLineRow('refunds', 'Refunds', '−₹2,400'),
    ],
  ),
);
