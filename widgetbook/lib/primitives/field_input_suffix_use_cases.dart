import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Text-entry suffix and clear states',
  type: CatchFieldTrailingRow,
  path: '[Core primitives]/Fields',
)
Widget fieldInputSuffixStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Text-entry trailing content',
  catalogId: 'catch.field.trailing',
  children: [
    WidgetbookTextControllerScope(
      initialText: 'A short note',
      builder: (context, controller) => CatchField.input(
        title: 'Clear with fallback',
        contractExemption: 'Catalog-only text-entry suffix fixture.',
        controller: controller,
        showClearButton: true,
        trailing: Icon(CatchIcons.check),
      ),
    ),
    WidgetbookTextControllerScope(
      initialText: 'Confirmed',
      builder: (context, controller) => CatchField.input(
        title: 'Suffix icon',
        contractExemption: 'Catalog-only text-entry suffix fixture.',
        controller: controller,
        trailing: Icon(CatchIcons.check),
      ),
    ),
    WidgetbookTextControllerScope(
      initialText: '',
      builder: (context, controller) => CatchField.input(
        title: 'Empty clear slot',
        contractExemption: 'Catalog-only text-entry suffix fixture.',
        controller: controller,
        showClearButton: true,
      ),
    ),
    WidgetbookTextControllerScope(
      initialText: 'Full text width',
      builder: (context, controller) => CatchField.input(
        title: 'No suffix',
        contractExemption: 'Catalog-only text-entry suffix fixture.',
        controller: controller,
      ),
    ),
  ],
);
