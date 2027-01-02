import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Native input and validation states',
  type: CatchFieldInput,
  path: '[Core primitives]/Fields',
)
Widget fieldTextEntryStates(BuildContext context) {
  final formKey = GlobalKey<FormState>();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    formKey.currentState?.validate();
  });
  return WidgetbookCatalogFrame(
    title: 'Field text entry',
    catalogId: 'catch.field.text_entry',
    children: [
      CatchField.input(
        title: 'Display name',
        initialValue: 'Aanya',
        helperText: 'Visible on your profile.',
      ),
      CatchField.input(
        title: 'Short introduction',
        initialValue: 'Coffee, conversation, and a walk by the river.',
        minLines: 2,
        maxLines: 3,
      ),
      CatchField.input(
        title: 'Invitation code',
        initialValue: 'ABCD',
        inputMode: CatchTextInputMode.inactiveWithoutSelection,
        leading: Icon(CatchIcons.ticket),
      ),
      CatchField.input(
        title: 'Private code',
        initialValue: '1234',
        inputVariant: CatchTextInputVariant.obscured,
        states: const <WidgetState>{WidgetState.disabled},
      ),
      Form(
        key: formKey,
        child: CatchField.input(
          title: 'Required name',
          onValidate: (value) =>
              value?.isNotEmpty == true ? null : 'Enter a name.',
        ),
      ),
      WidgetbookTextControllerScope(
        initialText: 'An editable introduction',
        builder: (context, controller) => CatchField.inputActions(
          title: 'Introduction',
          contract: const CatchContractFieldConstraints(
            path: 'preview.introduction',
            maxLength: 300,
          ),
          controller: controller,
          open: true,
          onOpenChanged: (_) {},
          onCancel: () {},
          onSubmit: () {},
        ),
      ),
    ],
  );
}
