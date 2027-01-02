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
      states: [
        'default',
        'value',
        'badge',
        'busy',
        'selected',
        'destructive',
        'unavailable',
      ],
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
            CatchLinkRow(
              title: 'Court 2',
              support: 'Asha and Dev against Riya and Manan',
              badge: CatchIndexRowBadge(
                label: '6 min over',
                tone: CatchBadgeTone.warning,
              ),
              onTap: widgetbookNoop,
            ),
            CatchLinkRow(title: 'Help', busy: true, onTap: null),
            CatchLinkRow(
              title: 'Open beside the list',
              selected: true,
              onTap: widgetbookNoop,
            ),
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
            ),
            CatchSettingRow(
              title: 'Weekly roundup',
              value: false,
              onChanged: _ignore,
            ),
            CatchSettingRow(
              title: 'Messages',
              support: 'Being saved',
              value: true,
              onChanged: null,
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
            ),
            CatchChoiceRow(
              title: 'Ask first',
              support: 'You approve each guest',
              selected: false,
              onTap: widgetbookNoop,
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
            ),
            CatchChoiceRow(
              title: 'Only your team',
              support: 'Nobody else can find or book it',
              selected: true,
              onTap: null,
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
    WidgetbookContractFrame(
      title: 'A label and its value',
      contractId: 'catch.index_row.fact',
      states: const ['short', 'long', 'action', 'unknown', 'note'],
      children: [
        const CatchSection(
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
            CatchFactRow(
              label: 'October 2026',
              value: null,
              badge: CatchIndexRowBadge(label: 'Paid'),
              meter: CatchIndexRowProgress(value: 32, max: 40, label: 'Paid'),
            ),
            CatchFactRow(
              rank: 1,
              label: 'The Lanterns',
              value: '12 points',
              selected: true,
            ),
          ],
        ),
        CatchSection(
          title: 'Good to know',
          children: [
            CatchFactRow(
              icon: CatchIcons.payment,
              label: 'Refunds',
              value: '24 hours',
              support: 'In full until a day before it starts',
            ),
            CatchFactRow(
              icon: CatchIcons.protected,
              label: 'Your number stays private',
              value: null,
              support: 'The host sees your name and your answers',
            ),
          ],
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchCountRow,
  path: '[Core primitives]/Rows',
)
Widget catchCountRowContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'One number to set',
      contractId: 'catch.index_row.count',
      states: const ['default', 'at-the-limit', 'locked'],
      children: [
        CatchSection(
          title: 'Round 3',
          children: [
            const CatchCountRow(
              title: 'The Lanterns',
              support: 'Table 4',
              value: 7,
              min: 0,
              max: 10,
              decreaseSemanticLabel: 'Take a point from The Lanterns',
              increaseSemanticLabel: 'Give The Lanterns a point',
              onChanged: _ignoreNumber,
            ),
            const CatchCountRow(
              title: 'Quiz Pro Quo',
              value: 0,
              min: 0,
              decreaseSemanticLabel: 'Take a point from Quiz Pro Quo',
              increaseSemanticLabel: 'Give Quiz Pro Quo a point',
              onChanged: _ignoreNumber,
            ),
            CatchCountRow(
              title: 'Each round',
              support: 'Locked while a round is on',
              value: 15,
              valueLabelBuilder: (minutes) => '$minutes min',
              decreaseSemanticLabel: 'Shorter rounds',
              increaseSemanticLabel: 'Longer rounds',
              onChanged: null,
            ),
          ],
        ),
      ],
    );

void _ignoreNumber(num _) {}
