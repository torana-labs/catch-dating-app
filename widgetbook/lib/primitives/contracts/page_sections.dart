// The case names its internal owner; construction uses CatchPageBody.sections.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/patterns/catch_sections_layout.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

CatchSection _section(String title, List<String> rows) => CatchSection(
  title: title,
  children: [
    for (final row in rows)
      CatchIndexRow(title: row, onTap: null, end: const CatchRowEnd.none()),
  ],
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionsLayout,
  path: '[Core primitives]/Sections',
)
Widget catchSectionsLayoutContractStates(BuildContext context) {
  final guests = _section('Guests', const ['Asha Rao', 'Kabir Shah']);
  final sales = _section('Sales', const ['Dinner for ten']);
  final reviews = _section('Reviews', const ['Rhea Kapoor']);
  return WidgetbookContractFrame(
    title: 'CatchPageBody.sections',
    contractId: 'catch.screen_body.sections_layout',
    states: const ['sections', 'empty-section', 'column'],
    children: [
      WidgetbookContractStateCard(
        label: 'sections',
        description: 'The page sets the space between its sections.',
        child: CatchPageBody.sections(children: [guests, sales, reviews]),
      ),
      WidgetbookContractStateCard(
        label: 'empty-section',
        description: 'A section with nothing to show leaves no gap.',
        child: CatchPageBody.sections(
          children: [guests, const SizedBox.shrink(), reviews],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'column',
        description: 'On a wide window the aside stands beside the sections.',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: WidgetbookPreviewLayout.desktopChromeWidth,
            child: CatchRoot(
              theme: widgetbookThemeOf(context),
              size: CatchWindowSize.expanded,
              child: CatchPageBody.sections(
                aside: [reviews],
                children: [guests, sales],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
