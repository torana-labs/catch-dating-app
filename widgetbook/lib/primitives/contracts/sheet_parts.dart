// Each case names a part that only the kit builds: a page's dock, a section or
// a sheet.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_button_width_layout.dart';
import 'package:catch_ui/src/components/catch_section_header.dart';
import 'package:catch_ui/src/components/catch_sheet_layout.dart';
import 'package:catch_ui/src/primitives/catch_overlay_scope.dart';
import 'package:catch_ui/src/primitives/catch_sheet_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchActionRow,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchActionRowContractStates(BuildContext context) {
  const save = CatchDockAction(label: 'Save', onPressed: widgetbookNoop);
  const cancel = CatchDockAction(label: 'Cancel', onPressed: widgetbookNoop);
  return const WidgetbookContractFrame(
    title: 'CatchActionRow',
    contractId: 'catch.bottom_action.action_row',
    states: [
      'one',
      'two',
      'removes',
      'way-out',
      'at-work',
      'equal',
      'equal-main-first',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'one',
        description: 'The main action alone fills the row.',
        child: CatchActionRow(primary: save),
      ),
      WidgetbookContractStateCard(
        label: 'two',
        description: 'Beside another it keeps its label’s width at the end.',
        child: CatchActionRow(primary: save, secondary: cancel),
      ),
      WidgetbookContractStateCard(
        label: 'removes',
        description: 'The other one deletes something, so it is red.',
        child: CatchActionRow(
          primary: save,
          secondary: CatchDockAction(
            label: 'Remove note',
            onPressed: widgetbookNoop,
            destructive: true,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'way-out',
        description: 'Nothing to save, so the way out is outlined.',
        child: CatchActionRow(
          secondary: CatchDockAction(label: 'Done', onPressed: widgetbookNoop),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'at-work',
        description: 'While one works the other takes no taps.',
        child: CatchActionRow(
          primary: CatchDockAction(
            label: 'Save',
            onPressed: widgetbookNoop,
            loading: true,
          ),
          secondary: cancel,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'equal',
        description: 'Two that weigh the same share the row.',
        child: CatchActionRow.equal([
          CatchDockAction(label: 'Move up', onPressed: widgetbookNoop),
          CatchDockAction(label: 'Move down', onPressed: widgetbookNoop),
        ]),
      ),
      WidgetbookContractStateCard(
        label: 'equal-main-first',
        description: 'The first is filled: most people want that one.',
        child: CatchActionRow.equal([
          CatchDockAction(label: 'Check in', onPressed: widgetbookNoop),
          CatchDockAction(label: 'Directions', onPressed: widgetbookNoop),
        ], mainFirst: true),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchButtonWidthLayout,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchButtonWidthContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchButtonWidthLayout',
      contractId: 'catch.button.width',
      states: const ['fills', 'keeps-its-words'],
      children: [
        for (final (label, width) in const [
          ('fills', 350.0),
          ('keeps-its-words', 760.0),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                child: const CatchButton(
                  label: 'Save changes',
                  fullWidth: true,
                  onPressed: widgetbookNoop,
                ),
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPrimaryActionButton,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchPrimaryActionButtonContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchPrimaryActionButton',
    contractId: 'catch.bottom_action.primary_button',
    states: const ['ink', 'event-color'],
    children: [
      const WidgetbookContractStateCard(
        label: 'ink',
        child: CatchPrimaryActionButton(
          CatchDockAction(label: 'Save', onPressed: widgetbookNoop),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'event-color',
        description: 'The one moment that belongs to the event’s format.',
        child: CatchRoot(
          format: CatchFormat.dinner,
          child: CatchPrimaryActionButton(
            CatchDockAction(
              label: 'Show the tables',
              icon: CatchIcons.spark,
              emphasis: CatchDockActionEmphasis.accent,
              onPressed: widgetbookNoop,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionHeader,
  path: '[Core primitives]/Sections',
)
Widget catchSectionHeaderContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchSectionHeader',
    contractId: 'catch.section.header',
    states: ['title', 'acts', 'opens', 'fact', 'under-the-title'],
    children: [
      WidgetbookContractStateCard(
        label: 'title',
        child: CatchSectionHeader(
          'Guests',
          variant: CatchTextVariant.sectionTitle,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'acts',
        description: 'A link that does something here.',
        child: CatchSectionHeader(
          'Filter',
          variant: CatchTextVariant.titleBar,
          action: CatchSectionAction(
            label: 'Reset all',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'opens',
        description: 'A link to another screen ends in a chevron.',
        child: CatchSectionHeader(
          'Guests',
          variant: CatchTextVariant.sectionTitle,
          action: CatchSectionAction.opens(
            label: 'All 14',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'fact',
        description: 'Only there to read, so it is grey.',
        child: CatchSectionHeader(
          'Guests',
          variant: CatchTextVariant.sectionTitle,
          action: CatchSectionAction.fact('3 before doors'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'under-the-title',
        description: 'With no room beside the title it drops under it.',
        child: SizedBox(
          width: WidgetbookPreviewLayout.compactControlWidth,
          child: CatchSectionHeader(
            'Everyone who came',
            variant: CatchTextVariant.sectionTitle,
            action: CatchSectionAction.fact('3 before doors'),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSheetLayout,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchSheetLayoutContractStates(BuildContext context) {
  const footer = CatchActionRow(
    primary: CatchDockAction(label: 'Save', onPressed: widgetbookNoop),
  );
  return const WidgetbookContractFrame(
    title: 'CatchSheetLayout',
    contractId: 'catch.sheet.layout',
    states: ['short', 'long', 'too-low'],
    children: [
      WidgetbookContractStateCard(
        label: 'short',
        description: 'As tall as what it holds.',
        child: CatchSheetLayout(
          footer: footer,
          child: CatchText('Meet beside the cafe entrance.'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'long',
        description: 'The button stays in view while the rest scrolls.',
        child: SizedBox(
          height: WidgetbookPreviewLayout.stateViewportHeight,
          child: CatchSheetLayout(
            footer: footer,
            child: SizedBox(
              height: WidgetbookPreviewLayout.phoneDeviceHeight,
              child: CatchText('Meet beside the cafe entrance.'),
            ),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'too-low',
        description: 'With too little room for both, the button scrolls too.',
        child: SizedBox(
          height: WidgetbookPreviewLayout.compactLabelWidth,
          child: CatchSheetLayout(
            footer: footer,
            child: CatchText('Meet beside the cafe entrance.'),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSheetScope,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchSheetScopeContractStates(BuildContext context) {
  const guests = CatchSection(
    title: 'Guests',
    children: [
      CatchIndexRow(title: 'Asha Rao', onTap: null, end: CatchRowEnd.none()),
    ],
  );
  return const WidgetbookContractFrame(
    title: 'CatchSheetScope',
    contractId: 'catch.sheet.scope',
    states: ['page', 'in-sheet'],
    children: [
      WidgetbookContractStateCard(
        label: 'page',
        description: 'In the guest app a page’s heading is large.',
        child: CatchRoot(register: CatchRegister.app, child: guests),
      ),
      WidgetbookContractStateCard(
        label: 'in-sheet',
        description: 'In a sheet it is as large as its rows.',
        child: CatchRoot(
          register: CatchRegister.app,
          child: CatchSheetScope(child: guests),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchOverlayScope,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchOverlayScopeContractStates(BuildContext context) {
  const sheet = CatchSheet.sections([
    CatchText('Doors and team names'),
  ], title: 'Edit the step');
  return const WidgetbookContractFrame(
    title: 'CatchOverlayScope',
    contractId: 'catch.sheet.overlay_scope',
    states: ['route', 'overlay'],
    children: [
      WidgetbookContractStateCard(
        label: 'route',
        description: 'The route dims the page, so the sheet is only itself.',
        child: sheet,
      ),
      WidgetbookContractStateCard(
        label: 'overlay',
        description: 'The sheet dims its page and stands on the bottom edge.',
        child: SizedBox(
          height: WidgetbookPreviewLayout.stateViewportHeight,
          child: CatchOverlayScope(child: sheet),
        ),
      ),
    ],
  );
}
