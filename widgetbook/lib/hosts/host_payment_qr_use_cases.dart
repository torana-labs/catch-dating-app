import 'package:catch_host_app/events/payment_qr_sheet.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';
import '../support/host_preview.dart';

@widgetbook.UseCase(
  name: 'Scan or choose a picture',
  type: HostPaymentQrSheet,
  path: '[P1 product surfaces]/Host/Organizer',
)
Widget hostPaymentQrSheetUseCase(BuildContext context) => hostPreview(
  const SizedBox(
    width: WidgetbookPreviewLayout.phoneChromeWidth,
    child: HostPaymentQrSheet(
      rail: CatalogTransferRail.nepalQr,
      cameraOn: false,
    ),
  ),
);
