import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSection,
  path: '[Core primitives]/Sections',
)
Widget catchSectionContractStates(BuildContext context) {
  List<Widget> fields() => [
    CatchTextField(label: 'Guest name', value: 'Asha Rao', onChanged: (_) {}),
    CatchTextField(label: 'Household', value: 'Rao', onChanged: (_) {}),
  ];
  return WidgetbookContractFrame(
    title: 'CatchSection',
    contractId: 'catch.section',
    states: const [
      'rows',
      'switch-with-settings',
      'intro-text',
      'footer',
      'mixed-modes',
      'single-field',
      'long-copy',
      'keyboard-focus',
      'tile',
      'link',
      'link-busy',
    ],
    children: [
      for (final (label, description, section) in [
        (
          'rows',
          'A title, then rows on the page edge. The section draws the lines.',
          CatchSection(
            title: 'Account',
            children: [
              CatchFactRow(label: 'Phone', value: '+91 98765 43210'),
              CatchLinkRow(
                title: 'Privacy',
                value: 'Private',
                onTap: widgetbookNoop,
              ),
            ],
          ),
        ),
        (
          'switch-with-settings',
          'Settings a switch turns on follow it in the same section.',
          CatchSection(
            title: 'Event policy',
            children: [
              CatchSettingRow(
                title: 'Separate caps',
                support: 'Set the most places each group can take.',
                value: true,
                onChanged: (_) {},
              ),
              CatchLinkRow(
                title: 'First group',
                value: '15 places',
                onTap: widgetbookNoop,
              ),
              CatchLinkRow(
                title: 'Second group',
                value: '15 places',
                onTap: widgetbookNoop,
              ),
            ],
          ),
        ),
        (
          'intro-text',
          'A paragraph introduces the rows, so no line sits under it.',
          CatchSection(
            title: 'Review your details',
            children: [
              const CatchText(
                'Check your name before saving.',
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              CatchFactRow(label: 'Name', value: 'Asha Rao'),
              CatchFactRow(label: 'City', value: 'Mumbai'),
            ],
          ),
        ),
        (
          'footer',
          'Support text under the rows.',
          CatchSection(
            title: 'Default event policy',
            footer: const CatchText(
              'Hosts can change these for each event.',
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            children: [CatchFactRow(label: 'Ages', value: '18 to 99')],
          ),
        ),
        (
          'mixed-modes',
          'A field with its own box gets no line beside it.',
          CatchSection(
            children: [
              CatchTextField(
                label: 'Display name',
                value: 'Asha',
                onChanged: (_) {},
              ),
              CatchTextField(
                label: 'Invite code',
                value: 'ABC',
                error: 'Use a six character invite code.',
                onChanged: (_) {},
              ),
              CatchLinkRow(title: 'Add another time', onTap: widgetbookNoop),
            ],
          ),
        ),
        (
          'single-field',
          'One row needs no lines.',
          CatchSection(
            children: [CatchFactRow(label: 'Event type', value: 'Dinner')],
          ),
        ),
        (
          'long-copy',
          'A long title wraps, and a long note drops under it.',
          CatchSection(
            title: 'Select an attendee, then choose a destination',
            note: 'Nobody is moved until you confirm',
            children: [
              CatchFactRow(
                label: 'Seating',
                value:
                    'Practice moving someone to another table. No real '
                    'seats change.',
              ),
            ],
          ),
        ),
        (
          'keyboard-focus',
          'The focused field draws the ring; the section stays still.',
          CatchSection(
            title: 'Profile',
            children: [
              CatchTextField(
                label: 'Public name',
                value: 'Asha',
                autofocus: true,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
        (
          'tile',
          'One small form that repeats down a page, and nothing else.',
          CatchStack(
            children: [
              CatchSurface(
                child: CatchSection(title: 'Guest 1', children: fields()),
              ),
              CatchSurface(
                child: CatchSection(title: 'Guest 2', children: fields()),
              ),
            ],
          ),
        ),
        (
          'link',
          'A link to the full list is gray with a chevron, like the rows.',
          CatchSection(
            title: 'This week',
            note: 'With an action, the note stands under the title',
            action: const CatchSectionAction.opens(
              label: 'All events',
              onPressed: widgetbookNoop,
            ),
            children: [
              CatchIndexRow(
                title: 'Long table supper',
                subtitle: '8:00 PM · 14 of 14 booked',
                onTap: widgetbookNoop,
                end: const CatchRowEnd.value('Full'),
              ),
            ],
          ),
        ),
        (
          'link-busy',
          'While a link that acts here is being done, a spinner takes its place.',
          CatchSection(
            title: 'This week',
            action: const CatchSectionAction(
              label: 'Refresh',
              busy: true,
              onPressed: widgetbookNoop,
            ),
            children: [
              CatchIndexRow(
                title: 'Long table supper',
                onTap: widgetbookNoop,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookContractFieldWidth(child: section),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchStepRowsLayout,
  path: '[Core primitives]/Sections',
)
Widget catchStepRowsLayoutContractStates(BuildContext context) {
  Widget rows(int count) => CatchRoot(
    theme: widgetbookThemeOf(context),
    child: CatchStepRowsLayout(
      dividers: CatchSectionPlacement.between,
      children: [
        for (var guest = 1; guest <= count; guest++)
          CatchIndexRow(
            title: 'Guest $guest',
            density: CatchIndexRowSize.regular,
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
      ],
    ),
  );

  return WidgetbookContractFrame(
    title: 'CatchStepRowsLayout',
    contractId: 'catch.section.step_rows',
    states: const ['whole', 'stepped'],
    children: [
      WidgetbookContractStateCard(
        label: 'whole',
        description: 'A short list is built at once.',
        child: rows(3),
      ),
      WidgetbookContractStateCard(
        label: 'stepped',
        description: 'A list of 700 builds 100 rows at a time as it scrolls.',
        child: SizedBox(
          height: WidgetbookPreviewLayout.compactPreviewExtent,
          child: SingleChildScrollView(child: rows(700)),
        ),
      ),
    ],
  );
}
