import 'package:catch_dating_app/event_success/presentation/event_success_questionnaire_config_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'preview.dart';

@widgetbook.UseCase(
  name: "CustomQuestionnaireSection",
  type: CustomQuestionnaireSection,
  path:
      "[P1 product surfaces]/Event Success strict coverage/Questionnaire editor folded states",
)
Widget eventSuccessStrictCustomQuestionnaireFields(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.questionnaire,
    componentName: "CustomQuestionnaireSection",
  );
}

@widgetbook.UseCase(
  name: "EventSuccessQuestionnaireConfigEditor",
  type: EventSuccessQuestionnaireConfigEditor,
  path:
      "[P1 product surfaces]/Event Success strict coverage/Questionnaire editor folded states",
)
Widget eventSuccessStrictEventSuccessQuestionnaireConfigEditor(
  BuildContext context,
) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.questionnaire,
    componentName: "EventSuccessQuestionnaireConfigEditor",
  );
}

@widgetbook.UseCase(
  name: "CustomQuestionnaireField",
  type: CustomQuestionnaireField,
  path:
      "[P1 product surfaces]/Event Success strict coverage/Questionnaire editor folded states",
)
Widget eventSuccessStrictCustomQuestionnaireField(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.questionnaire,
    componentName: "CustomQuestionnaireField",
  );
}
