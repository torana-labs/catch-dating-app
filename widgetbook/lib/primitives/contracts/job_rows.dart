import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchLinkRow,
  path: '[Core primitives]/Rows',
)
Widget catchLinkRowContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'A row that opens something',
      contractId: 'catch.index_row.link',
      states: ['default', 'value', 'busy', 'destructive', 'unavailable'],
      children: [
        const CatchSection(
          title: 'Account',
          children: [
            CatchLinkRow(
              title: 'Messages',
              support: 'Choose which messages reach you',
              onTap: widgetbookNoop,
            ),
            CatchLinkRow(
              title: 'Refund policy',
              value: '24 hours',
              onTap: widgetbookNoop,
            ),
            CatchLinkRow(title: 'Help', busy: true, onTap: null),
            CatchLinkRow(title: 'Terms', onTap: null),
            CatchLinkRow(
              title: 'Delete account',
              destructive: true,
              onTap: widgetbookNoop,
            ),
          ],
        ),
        CatchSection(
          title: 'With icons',
          children: [
            CatchLinkRow(
              title: 'Every regular',
              icon: CatchIcons.people,
              value: '42',
              onTap: widgetbookNoop,
            ),
            CatchLinkRow(
              title: 'Export people',
              icon: CatchIcons.document,
              onTap: widgetbookNoop,
            ),
          ],
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSettingRow,
  path: '[Core primitives]/Rows',
)
Widget catchSettingRowContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'One thing that is on or off',
      contractId: 'catch.index_row.setting',
      states: const ['on', 'off', 'locked', 'large-text'],
      children: [
        const CatchSection(
          title: 'Notifications',
          children: [
            CatchSettingRow(
              title: 'Event reminders',
              support: 'The day before and two hours before',
              value: true,
              onChanged: _ignore,
              contractExemption: 'Story.',
            ),
            CatchSettingRow(
              title: 'Weekly roundup',
              value: false,
              onChanged: _ignore,
              contractExemption: 'Story.',
            ),
            CatchSettingRow(
              title: 'Messages',
              support: 'Being saved',
              value: true,
              onChanged: null,
              contractExemption: 'Story.',
            ),
          ],
        ),
        // Beside the switch "recommendations" would break, so it drops.
        MediaQuery.withClampedTextScaling(
          minScaleFactor: 2,
          child: const CatchSection(
            title: 'Large text',
            children: [
              CatchSettingRow(
                title: 'Event recommendations',
                value: true,
                onChanged: _ignore,
                contractExemption: 'Story.',
              ),
            ],
          ),
        ),
      ],
    );

void _ignore(bool _) {}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchChoiceRow,
  path: '[Core primitives]/Rows',
)
Widget catchChoiceRowContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'One answer to a question',
      contractId: 'catch.index_row.choice',
      states: [
        'default',
        'selected',
        'disabled-by-null-action',
        'locked-selected',
      ],
      children: [
        CatchSection(
          title: 'Who can book',
          children: [
            CatchChoiceRow(
              title: 'Anyone',
              support: 'First come, first served',
              selected: true,
              onTap: widgetbookNoop,
              contractExemption: 'Story.',
            ),
            CatchChoiceRow(
              title: 'Ask first',
              support: 'You approve each guest',
              selected: false,
              onTap: widgetbookNoop,
              contractExemption: 'Story.',
            ),
          ],
        ),
        CatchSection(
          title: 'Who can find it',
          footer: CatchText(
            'This event has already started, so it can’t be published.',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            CatchChoiceRow(
              title: 'Everyone',
              support: 'On your page and in Explore',
              selected: false,
              onTap: null,
              contractExemption: 'Story.',
            ),
            CatchChoiceRow(
              title: 'Only your team',
              support: 'Nobody else can find or book it',
              selected: true,
              onTap: null,
              contractExemption: 'Story.',
            ),
          ],
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFactRow,
  path: '[Core primitives]/Rows',
)
Widget catchFactRowContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'A label and its value',
      contractId: 'catch.index_row.fact',
      states: ['short', 'long', 'action', 'unknown'],
      children: [
        CatchSection(
          title: 'Receipt',
          children: [
            CatchFactRow(label: 'Paid', value: '₹500'),
            CatchFactRow(
              label: 'Where',
              value: '14 Lantern Lane, Old Mill Quarter, Riverside, 400050',
            ),
            CatchFactRow(
              label: 'Order',
              value: 'ORD-2041',
              action: CatchRowEndAction(
                label: 'Copy',
                onPressed: widgetbookNoop,
              ),
            ),
            CatchFactRow(label: 'Paid on', value: null),
          ],
        ),
      ],
    );
