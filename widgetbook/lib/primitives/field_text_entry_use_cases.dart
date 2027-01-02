import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'The box of every typed field',
  type: CatchFieldInput,
  path: '[Core primitives]/Fields',
)
Widget fieldTextEntryStates(BuildContext context) {
  void ignore(String _) {}
  return WidgetbookCatalogFrame(
    title: 'The box of every typed field',
    catalogId: 'catch.field.text_entry',
    children: [
      for (final (label, text, build) in [
        (
          'Saving',
          'Aanya',
          (TextEditingController controller) => CatchFieldInput(
            label: 'Saving',
            controller: controller,
            status: CatchTextFieldStatus.saving,
            onChanged: ignore,
          ),
        ),
        (
          'Saved',
          'Aanya',
          (TextEditingController controller) => CatchFieldInput(
            label: 'Saved',
            controller: controller,
            status: CatchTextFieldStatus.saved,
            onChanged: ignore,
          ),
        ),
        (
          'Price',
          '499',
          (TextEditingController controller) => CatchFieldInput(
            label: 'Price',
            controller: controller,
            prefix: '₹',
            suffix: 'per place',
            onChanged: ignore,
          ),
        ),
        (
          'Locked',
          '1234',
          (TextEditingController controller) => CatchFieldInput(
            label: 'Locked',
            controller: controller,
            variant: CatchTextInputVariant.obscured,
            onChanged: null,
          ),
        ),
      ])
        WidgetbookTextControllerScope(
          key: ValueKey(label),
          initialText: text,
          builder: (context, controller) => build(controller),
        ),
    ],
  );
}
