import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

List<CatchLinkedTextPart> _termsLine({required bool linked}) => [
  const CatchLinkedTextPart('By continuing you agree to the '),
  CatchLinkedTextPart.link('Terms', onTap: linked ? () {} : null),
  const CatchLinkedTextPart(' and the '),
  CatchLinkedTextPart.link('Privacy policy', onTap: linked ? () {} : null),
  const CatchLinkedTextPart('.'),
];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchLinkedText,
  path: '[Core primitives]/Text',
)
Widget catchLinkedTextContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchLinkedText',
    contractId: 'catch.linked_text',
    states: const ['linked', 'unlinked', 'centered', 'night'],
    children: [
      WidgetbookContractStateCard(
        label: 'linked',
        description:
            'Quiet supporting ink, with each link a step darker and '
            'underlined.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchLinkedText(parts: _termsLine(linked: true)),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'unlinked',
        description:
            'A link with nothing to open, such as a document with no '
            'address, reads as plain text.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchLinkedText(parts: _termsLine(linked: false)),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'centered',
        description: 'Under a centered form, the line centers with it.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchLinkedText(
            parts: _termsLine(linked: true),
            align: TextAlign.center,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'The ink steps invert with the theme.',
        child: CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchLinkedText(parts: _termsLine(linked: true)),
        ),
      ),
    ],
  );
}
