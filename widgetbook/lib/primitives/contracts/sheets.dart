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
  return WidgetbookContractFrame(
    title: 'CatchSheet',
    contractId: 'catch.sheet',
    states: const [
      'plain',
      'branded',
      'badge',
      'action',
      'keyboard-safe',
      'scrollable',
      'without-grabber',
      'filter',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'filter',
        child: CatchSheet.filter(
          title: 'Filters',
          closeLabel: 'Close',
          onClose: widgetbookNoop,
          child: CatchSection.choiceGroup(
            first: true,
            title: 'Purpose',
            child: CatchChoiceInput<String>(
              values: const ['Application', 'Registration', 'Intake'],
              selected: const {'Application', 'Intake'},
              itemLabelBuilder: (value) => value,
              mode: CatchChipMode.multiple,
              allowEmptySelection: true,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'plain',
        child: CatchSheet(
          title: 'Invite guests',
          subtitle: 'Share this event with people who fit the format.',
          child: WidgetbookFrame(child: Text('Invites close at 6 PM.')),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'branded',
        child: CatchSheet(
          glyph: CatchIcons.sparkle,
          title: 'Good fit',
          subtitle: 'Guests will see this before joining.',
          child: Text('Keep it social, specific, and short.'),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'badge',
        child: CatchSheet(
          title: 'Invite guests',
          badge: 'Host',
          child: Text('Host-only invite controls.'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'action',
        child: CatchSheet(
          title: 'Invite guests',
          footer: CatchButton(
            label: 'Copy invite link',
            fullWidth: true,
            onPressed: widgetbookNoop,
          ),
          child: const Text('Copy a shareable invite link.'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'keyboard-safe',
        child: CatchSheet(
          title: 'Arrival note',
          keyboardSafe: true,
          child: CatchField.input(
            copy: catchFieldCopy(context.l10n),
            title: 'Note',
            initialValue: 'Meet beside the cafe entrance.',
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'without-grabber',
        child: CatchSheet(
          title: 'Embedded sheet',
          grabber: false,
          child: Text('Used when a parent already owns the grab handle.'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'scrollable',
        child: SizedBox(
          height: WidgetbookPreviewLayout.stateViewportHeight,
          child: CatchSheet(
            title: 'Review answers',
            mode: CatchSheetMode.scrollable,
            child: Column(
              children: [
                for (var i = 0; i < 12; i++)
                  CatchField.read(
                    copy: catchFieldCopy(context.l10n),
                    title: 'Question ${i + 1}',
                    body: 'Submitted answer',
                  ),
              ],
            ),
          ),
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
    states: ['title-subtitle', 'trailing', 'title-only'],
    children: [
      WidgetbookContractStateCard(
        label: 'title-subtitle',
        child: CatchSheetHeader(
          title: 'Invite guests',
          subtitle: 'Share this event with people who fit the format.',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'trailing',
        child: CatchSheetHeader(
          title: 'Filters',
          subtitle: 'Tune what shows up first.',
          trailing: CatchBadge(label: '2', tone: CatchBadgeTone.gold),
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
          glyph: CatchIcons.sparkle,
          title: 'Good fit',
          subtitle: 'Guests will see this before joining.',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'trailing',
        child: CatchSheetHeader.branded(
          glyph: CatchIcons.hostBadge,
          title: 'Set up payouts',
          subtitle: 'Powered by Stripe',
          trailing: Text('Soon'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'title-only',
        child: CatchSheetHeader.branded(
          glyph: CatchIcons.settingsOutlined,
          title: 'Sheet settings',
        ),
      ),
    ],
  );
}
