import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _exempt = 'A Widgetbook specimen stores nothing.';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSettingsBody,
  path: '[Core primitives]/Sections',
)
Widget catchSettingsBodyContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchSettingsBody',
      contractId: 'catch.screen_body.settings',
      states: const ['default', 'saving', 'header'],
      children: [
        for (final (label, saving, failed) in const [
          ('default', false, false),
          ('saving', true, false),
          ('header', false, true),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: CatchSettingsBody(
              header: failed
                  ? CatchNotice.inline(
                      tone: CatchNoticeTone.danger,
                      body: 'Your account didn’t load.',
                    )
                  : null,
              groups: [
                CatchSettingsGroup(
                  title: 'You',
                  rows: [
                    CatchLinkRow(
                      title: 'Name and bio',
                      value: 'Asha Rao',
                      onTap: saving ? null : widgetbookNoop,
                    ),
                    const CatchFactRow(
                      label: 'Phone number',
                      value: '+91 98700 00001',
                    ),
                  ],
                ),
                CatchSettingsGroup(
                  title: 'Account',
                  rows: [
                    CatchSettingRow(
                      title: 'Tell me about messages',
                      support: 'When a guest writes to you.',
                      value: true,
                      contractExemption: _exempt,
                      onChanged: saving ? null : (_) {},
                    ),
                    CatchLinkRow(
                      title: 'Delete account',
                      destructive: true,
                      onTap: saving ? null : widgetbookNoop,
                    ),
                  ],
                ),
              ],
              leave: CatchSettingsLeave(
                label: 'Sign out',
                busy: saving,
                onPressed: saving ? null : widgetbookNoop,
              ),
              footnote: 'Version 1.0.1',
            ),
          ),
      ],
    );
