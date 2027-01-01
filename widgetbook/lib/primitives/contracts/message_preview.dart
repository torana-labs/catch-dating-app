import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMessagePreview,
  path: '[Core primitives]/Product composites',
)
Widget catchMessagePreviewContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchMessagePreview',
      contractId: 'catch.message_preview',
      states: const ['plain', 'with-actions', 'with-error'],
      children: [
        const WidgetbookContractStateCard(
          label: 'plain',
          child: CatchMessagePreview(
            title: 'Everyone gets this',
            text: 'Next stop: Copperleaf. We leave in 10 minutes.',
          ),
        ),
        WidgetbookContractStateCard(
          label: 'with-actions',
          child: CatchMessagePreview(
            title: 'Tara gets this on WhatsApp',
            note: 'Opens WhatsApp. You press Send there.',
            text:
                'Hi Tara! There’s a place for you on the Sunday run. '
                'The offer is open until Friday at 9 PM.',
            actions: [
              CatchButton(
                label: 'Open WhatsApp',
                fullWidth: true,
                onPressed: () {},
              ),
              CatchButton(
                label: 'Copy',
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
        WidgetbookContractStateCard(
          label: 'with-error',
          child: CatchMessagePreview(
            title: 'Ask Tara to pay',
            text: 'Lantern Lane is offering you a spot on the Sunday run.',
            error: 'The payment request didn’t send. Try again.',
            actions: [
              CatchButton(
                label: 'Send payment request',
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ],
    );
