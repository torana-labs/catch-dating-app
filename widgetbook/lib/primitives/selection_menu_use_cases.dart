import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

final _choices = [
  CatchSelectionMenuItem(value: 'recent', label: 'Last seen'),
  CatchSelectionMenuItem(
    value: 'attended',
    label: 'Most attended',
    sublabel: 'Highest event attendance first',
    icon: CatchIcons.people,
  ),
  CatchSelectionMenuItem(value: 'name', label: 'Name', enabled: false),
];

@widgetbook.UseCase(
  name: 'Selected and disabled choices',
  type: CatchSelectionSheet,
  path: '[Core primitives]/Menus',
)
Widget selectionSheetStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Selection sheet',
  catalogId: 'catch.menu.selection_sheet',
  children: [
    for (final selected in ['recent', 'attended'])
      Align(
        child: SizedBox(
          width: WidgetbookPreviewLayout.phoneChromeWidth,
          child: CatchSelectionSheet<String>(
            title: 'Sort customers',
            subtitle: 'Choose how this list is ordered.',
            items: _choices,
            value: selected,
          ),
        ),
      ),
  ],
);
