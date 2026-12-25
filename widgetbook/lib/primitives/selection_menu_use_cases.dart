import 'package:catch_tokens/catch_tokens.dart';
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

@widgetbook.UseCase(
  name: 'Custom trigger at window boundaries',
  type: CatchSelectionMenu,
  path: '[Core primitives]/Menus',
)
Widget adaptiveSelectionMenuStates(BuildContext context) {
  var selected = 'recent';
  return WidgetbookCatalogFrame(
    title: 'Custom selection trigger',
    catalogId: 'catch.menu.selection_menu',
    children: [
      for (final width in [599.0, 600.0, 840.0]) ...[
        CatchText(
          '${width.toInt()} px window',
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
          maxLines: 1,
        ),
        MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(width, WidgetbookPreviewLayout.previewWindowHeight),
          ),
          child: StatefulBuilder(
            builder: (context, setState) => CatchSelectionMenu<String>.adaptive(
              title: 'Sort customers',
              items: _choices,
              value: selected,
              onSelected: (value) => setState(() => selected = value),
              builder: (context, item, open, toggle) =>
                  CatchButton.text(label: item.label, onPressed: toggle),
            ),
          ),
        ),
      ],
    ],
  );
}

@widgetbook.UseCase(
  name: 'Visible trigger at window boundaries',
  type: CatchSelectionMenu,
  path: '[Core primitives]/Menus',
)
Widget adaptiveSelectionControlStates(BuildContext context) {
  var selected = 'attended';
  return WidgetbookCatalogFrame(
    title: 'Visible selection control',
    catalogId: 'catch.menu.selection_menu',
    children: [
      for (final width in [599.0, 600.0, 840.0]) ...[
        CatchText(
          '${width.toInt()} px window',
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.secondary,
          maxLines: 1,
        ),
        MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(width, WidgetbookPreviewLayout.previewWindowHeight),
          ),
          child: StatefulBuilder(
            builder: (context, setState) => CatchSelectionMenu<String>.control(
              title: 'Sort customers',
              tooltip: 'Sort customers',
              items: _choices,
              value: selected,
              labelBuilder: (item) => 'Sort: ${item.label}',
              onSelected: (value) => setState(() => selected = value),
            ),
          ),
        ),
        gapH8,
      ],
    ],
  );
}
