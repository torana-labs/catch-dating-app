// The annotation names an internal owner; every row comes from a public API.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_row_clip_scope.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRowClipScope,
  path: '[Core primitives]/Sections',
)
Widget catchRowClipScopeContractStates(BuildContext context) {
  final row = CatchChoiceRow(
    title: 'Everyone who came',
    selected: true,
    onTap: widgetbookNoop,
  );
  return WidgetbookContractFrame(
    title: 'CatchRowClipScope',
    contractId: 'catch.section.row_clip',
    states: const ['clipped', 'loose'],
    children: [
      for (final (label, register, description) in [
        (
          'clipped',
          CatchRegister.quiet,
          'In a box the row’s ground runs to the sides of that box.',
        ),
        (
          'loose',
          CatchRegister.app,
          'On the page it runs to the sides of the page.',
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookContractFieldWidth(
            child: CatchRoot(
              register: register,
              child: CatchSection(children: [row]),
            ),
          ),
        ),
    ],
  );
}
