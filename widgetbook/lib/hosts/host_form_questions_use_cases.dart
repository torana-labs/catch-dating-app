import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/form_rules_section.dart';
import 'package:catch_host_app/forms/form_section_sheet.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'host_form_workspace_use_cases.dart';
import 'operations/preview.dart';

const _path = '[P1 product surfaces]/Host operations/Forms';
const _organizerId = 'preview-organizer';
const _formId = 'preview-form';

class _PreviewEditor extends HostFormEditorController {
  @override
  bool editorBoundTo(String? accountId) => true;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) async =>
      hostFormPreviewState;
}

Widget _frame(Widget child) => WidgetbookHostDeviceFrame(
  child: CatchRoot(
    child: CatchScreen(body: CatchPageBody.screen(child: child)),
  ),
);

@widgetbook.UseCase(
  name: 'Question settings',
  type: HostFormQuestionSheet,
  path: _path,
)
Widget hostFormQuestionSheetPreview(BuildContext context) => ProviderScope(
  overrides: [
    hostFormEditorControllerProvider(
      _organizerId,
      _formId,
    ).overrideWith(_PreviewEditor.new),
  ],
  child: Consumer(
    builder: (context, ref, _) => _frame(
      HostFormQuestionSheet(
        definition: hostFormPreviewState.editor.definition,
        sectionIndex: 0,
        questionIndex: 0,
        editor: ref.read(
          hostFormEditorControllerProvider(_organizerId, _formId).notifier,
        ),
        onRemoved: () {},
      ),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Answer rules',
  type: HostFormRulesSection,
  path: _path,
)
Widget hostFormRulesSectionPreview(BuildContext context) => _frame(
  HostFormRulesSection(
    question:
        hostFormPreviewState.editor.definition.sections.first.questions.first,
    onChanged: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'Two choices of three',
  type: HostFormChoiceField,
  path: _path,
)
Widget hostFormChoiceFieldPreview(BuildContext context) => _frame(
  CatchFormScope(
    limits: hostFormQuestionLimits,
    child: CatchSection(
      children: [
        for (final (index, choice) in const ['Easy', 'Steady'].indexed)
          HostFormChoiceField(
            optionId: choice,
            number: index + 1,
            value: choice,
            onChanged: (_) {},
            onRemove: () {},
          ),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Choose an answer type',
  type: HostFormKindPicker,
  path: _path,
)
Widget hostFormKindPickerPreview(BuildContext context) =>
    _frame(const HostFormKindPicker());

@widgetbook.UseCase(
  name: 'Edit a section',
  type: HostFormSectionSheet,
  path: _path,
)
Widget hostFormSectionSheetPreview(BuildContext context) => _frame(
  HostFormSectionSheet(
    title: 'About you',
    index: 0,
    count: 2,
    questionCount: 3,
    sectionId: 'preview-section',
    onTitleChanged: (_) {},
    onMove: (_) {},
    onRemove: () {},
  ),
);
