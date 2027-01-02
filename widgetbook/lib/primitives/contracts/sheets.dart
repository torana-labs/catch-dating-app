import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_frame.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSheet,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchSheetContractStates(BuildContext context) {
  final choices = CatchSection(
    title: 'Status',
    children: [
      for (final (label, selected) in [
        ('Every status', true),
        ('Open', false),
        ('Closed', false),
      ])
        CatchMenuRow<String>.sheet(
          item: CatchMenuItem<String>(
            value: label,
            label: label,
            selected: selected,
            variant: CatchMenuItemVariant.choice,
          ),
          onSelected: (_, _) {},
        ),
    ],
  );
  final note = CatchFieldLanes.single(
    child: CatchField.input(
      copy: catchFieldCopy(context.l10n),
      title: 'Arrival note',
      initialValue: 'Meet beside the cafe entrance.',
    ),
  );
  return WidgetbookContractFrame(
    title: 'CatchSheet',
    contractId: 'catch.sheet',
    states: const [
      'sections',
      'two-buttons',
      'failed',
      'saving',
      'saves-as-you-go',
      'scrolls',
      'child',
      'branded',
      'badge',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'sections',
        child: CatchSheet.sections(
          [choices, note],
          title: 'Invite guests',
          subtitle: 'Share this event with people who fit the format.',
          primary: const CatchDockAction(
            label: 'Copy invite link',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'two-buttons',
        child: CatchSheet.sections(
          [note],
          title: 'Edit arrival note',
          primary: const CatchDockAction(
            label: 'Save',
            onPressed: widgetbookNoop,
          ),
          secondary: const CatchDockAction(
            label: 'Remove note',
            onPressed: widgetbookNoop,
            destructive: true,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'failed',
        child: CatchSheet.sections(
          [note],
          title: 'Edit arrival note',
          primary: const CatchDockAction(
            label: 'Save',
            onPressed: widgetbookNoop,
          ),
          error: 'Your note didn’t save. Try again.',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'saving',
        child: CatchSheet.sections(
          [note],
          title: 'Edit arrival note',
          primary: const CatchDockAction(
            label: 'Save',
            onPressed: widgetbookNoop,
            loading: true,
          ),
          secondary: const CatchDockAction(
            label: 'Cancel',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'saves-as-you-go',
        child: CatchSheet.sections(
          [choices],
          title: 'Filter',
          action: const CatchSectionAction(
            label: 'Reset all',
            onPressed: widgetbookNoop,
          ),
          secondary: const CatchDockAction(
            label: 'Done',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'scrolls',
        child: SizedBox(
          height: WidgetbookPreviewLayout.stateViewportHeight,
          child: CatchSheet.sections(
            [choices, note, choices],
            title: 'Review answers',
            primary: const CatchDockAction(
              label: 'Send',
              onPressed: widgetbookNoop,
            ),
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'child',
        child: CatchSheet.standard(
          title: 'Invite guests',
          child: WidgetbookFrame(child: Text('Invites close at 6 PM.')),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'branded',
        child: CatchSheet.standard(
          glyph: CatchIcons.spark,
          title: 'Good fit',
          subtitle: 'Guests will see this before joining.',
          child: const Text('Keep it social, specific, and short.'),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'badge',
        child: CatchSheet.standard(
          title: 'Invite guests',
          badge: 'Host',
          child: Text('Host-only invite controls.'),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Plain header states',
  type: CatchSheetHeader,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchPlainSheetHeaderContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchSheetHeader',
    contractId: 'catch.sheet.header',
    states: ['title-subtitle', 'action', 'title-only'],
    children: [
      WidgetbookContractStateCard(
        label: 'title-subtitle',
        child: CatchSheetHeader(
          title: 'Invite guests',
          subtitle: 'Share this event with people who fit the format.',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'action',
        child: CatchSheetHeader(
          title: 'Filter',
          subtitle: 'Tune what shows up first.',
          action: CatchSectionAction(
            label: 'Reset all',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'title-only',
        child: CatchSheetHeader(title: 'Embedded sheet'),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Branded header states',
  type: CatchSheetHeader,
  path: '[Core primitives]/Sheets and footers',
)
Widget catchBrandedSheetHeaderContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchSheetHeader.branded',
    contractId: 'catch.sheet.header',
    states: const ['title-subtitle', 'trailing', 'title-only'],
    children: [
      WidgetbookContractStateCard(
        label: 'title-subtitle',
        child: CatchSheetHeader.branded(
          glyph: CatchIcons.spark,
          title: 'Good fit',
          subtitle: 'Guests will see this before joining.',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'trailing',
        child: CatchSheetHeader.branded(
          glyph: CatchIcons.host,
          title: 'Set up payouts',
          subtitle: 'Powered by Stripe',
          trailing: Text('Soon'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'title-only',
        child: CatchSheetHeader.branded(
          glyph: CatchIcons.settings,
          title: 'Sheet settings',
        ),
      ),
    ],
  );
}
