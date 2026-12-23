import 'package:catch_pages/event/widgets/organizer_payment_method_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

@widgetbook.UseCase(
  name: 'Quote with and without a refund deadline',
  type: OrganizerPaymentMethodSheet,
  path: '[P1 product surfaces]/Events/Booking',
)
Widget organizerPaymentMethodSheetPreview(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'Payment page',
      catalogId: 'event.organizer_payment_method',
      children: [
        WidgetbookPageStateCard(
          label: 'Refundable until a deadline',
          child: WidgetbookContentFrame(
            child: OrganizerPaymentMethodSheet(
              amountPaise: 50000,
              currency: 'INR',
              providerLabel: 'Razorpay',
              refundDeadline: DateTime(2026, 11, 1, 19),
            ),
          ),
        ),
        const WidgetbookPageStateCard(
          label: 'No refund deadline',
          child: WidgetbookContentFrame(
            child: OrganizerPaymentMethodSheet(
              amountPaise: 12550,
              currency: 'INR',
              providerLabel: 'Razorpay',
            ),
          ),
        ),
      ],
    );
