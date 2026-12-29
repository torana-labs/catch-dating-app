import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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
  final copy = catchFieldCopy(context.l10n);
  List<Widget> fields() => [
    CatchField.input(copy: copy, title: 'Guest name', initialValue: 'Asha Rao'),
    CatchField.input(copy: copy, title: 'Household', initialValue: 'Rao'),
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
      'menu',
      'link',
    ],
    children: [
      for (final (label, description, section) in [
        (
          'rows',
          'A title, then rows on the page edge. The section draws the lines.',
          CatchSection(
            title: 'Account',
            children: [
              CatchField.read(
                copy: copy,
                icon: CatchIcons.phone,
                title: 'Phone',
                body: '+91 98765 43210',
              ),
              CatchField.nav(
                copy: copy,
                icon: CatchIcons.locked,
                title: 'Privacy',
                body: 'Private',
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
              CatchField.toggle(
                copy: copy,
                title: 'Separate caps',
                body: 'Set the most places each group can take.',
                value: true,
                onChanged: (_) {},
              ),
              CatchField.nav(
                copy: copy,
                title: 'First group',
                body: '15 places',
                onTap: widgetbookNoop,
              ),
              CatchField.nav(
                copy: copy,
                title: 'Second group',
                body: '15 places',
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
              CatchField.read(copy: copy, title: 'Name', body: 'Asha Rao'),
              CatchField.read(copy: copy, title: 'City', body: 'Mumbai'),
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
            children: [
              CatchField.read(copy: copy, title: 'Ages', body: '18 to 99'),
            ],
          ),
        ),
        (
          'mixed-modes',
          'A field with its own box gets no line beside it.',
          CatchSection(
            children: [
              CatchField.input(
                copy: copy,
                title: 'Display name',
                initialValue: 'Asha',
                icon: CatchIcons.person,
              ),
              CatchField.input(
                copy: copy,
                title: 'Invite code',
                initialValue: 'ABC',
                icon: CatchIcons.key,
                error: 'Use a six character invite code.',
              ),
              CatchField.add(
                copy: copy,
                title: 'Add another time',
                icon: CatchIcons.add,
                onTap: widgetbookNoop,
              ),
            ],
          ),
        ),
        (
          'single-field',
          'One row needs no lines.',
          CatchSection(
            children: [
              CatchField.read(
                copy: copy,
                title: 'Event type',
                body: 'Dinner',
                icon: CatchIcons.activityDinner,
              ),
            ],
          ),
        ),
        (
          'long-copy',
          'A long title wraps, and a long note drops under it.',
          CatchSection(
            title: 'Select an attendee, then choose a destination',
            note: 'Nobody is moved until you confirm',
            children: [
              CatchField.read(
                copy: copy,
                title: 'Seating',
                body:
                    'Practice moving someone to another table. No real '
                    'seats change.',
                bodyMaxLines: 4,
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
              CatchField.input(
                copy: copy,
                title: 'Public name',
                initialValue: 'Asha',
                autofocus: true,
              ),
            ],
          ),
        ),
        (
          'tile',
          'One small form that repeats down a page, and nothing else.',
          CatchStack(
            children: [
              CatchSection(
                container: CatchSectionVariant.tile,
                title: 'Guest 1',
                children: fields(),
              ),
              CatchSection(
                container: CatchSectionVariant.tile,
                title: 'Guest 2',
                children: fields(),
              ),
            ],
          ),
        ),
        (
          'menu',
          'A fixed set of doors, boxed. The heading lines up with their text.',
          CatchSection(
            container: CatchSectionVariant.menu,
            title: 'Money',
            children: [
              CatchIndexRow(
                title: 'Getting paid',
                subtitle: 'How ticket money reaches you',
                onTap: widgetbookNoop,
                end: const CatchRowEnd.value('Connected'),
              ),
              CatchIndexRow(
                title: 'Sales',
                subtitle: 'Payments and refunds',
                onTap: widgetbookNoop,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
        ),
        (
          'link',
          'A link to the full list is gray with a chevron, like the rows.',
          CatchSection(
            title: 'This week',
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
