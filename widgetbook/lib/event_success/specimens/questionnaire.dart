import 'package:catch_host_app/live/assistance/event_success_plan_text_field.dart';
import 'package:catch_host_app/live/assistance/event_success_questionnaire_config_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'preview.dart';

@widgetbook.UseCase(
  name: 'CustomQuestionnaireSection',
  type: CustomQuestionnaireSection,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Questionnaire editor folded states',
)
Widget eventSuccessStrictCustomQuestionnaire(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.questionnaire,
    componentName: 'CustomQuestionnaireSection',
  );
}

@widgetbook.UseCase(
  name: 'EventSuccessQuestionnaireConfigEditor',
  type: EventSuccessQuestionnaireConfigEditor,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Questionnaire editor folded states',
)
Widget eventSuccessStrictEventSuccessQuestionnaireConfigEditor(
  BuildContext context,
) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.questionnaire,
    componentName: 'EventSuccessQuestionnaireConfigEditor',
  );
}

@widgetbook.UseCase(
  name: 'EventSuccessPlanTextField',
  type: EventSuccessPlanTextField,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Questionnaire editor folded states',
)
Widget eventSuccessStrictPlanTextField(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.questionnaire,
    componentName: 'EventSuccessPlanTextField',
  );
}
