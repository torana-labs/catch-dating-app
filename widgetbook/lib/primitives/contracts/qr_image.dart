import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _link = 'https://tempo.example/join';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchQrImage,
  path: '[Core primitives]/Product composites',
)
Widget catchQrImageContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'CatchQrImage',
      contractId: 'catch.qr_image',
      states: ['large', 'medium', 'spent', 'night'],
      children: [
        WidgetbookContractStateCard(
          label: 'large',
          child: CatchQrImage(value: _link, semanticLabel: 'Check-in QR'),
        ),
        WidgetbookContractStateCard(
          label: 'medium',
          child: CatchQrImage(
            value: _link,
            semanticLabel: 'Ticket code',
            size: CatchQrImageSize.md,
          ),
        ),
        WidgetbookContractStateCard(
          label: 'spent',
          child: CatchQrImage(
            value: _link,
            semanticLabel: 'Used ticket code',
            size: CatchQrImageSize.md,
            spent: true,
          ),
        ),
        WidgetbookContractStateCard(
          label: 'night',
          child: CatchRoot(
            theme: CatchThemeMode.night,
            child: Padding(
              padding: EdgeInsets.all(CatchSpacing.s4),
              child: CatchQrImage(value: _link, semanticLabel: 'Check-in QR'),
            ),
          ),
        ),
      ],
    );
