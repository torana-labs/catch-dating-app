import 'package:catch_dating_app/event_success/presentation/event_success_defaults_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'preview.dart';

@widgetbook.UseCase(
  name: "EventSuccessDefaultsSection",
  type: EventSuccessDefaultsSection,
  path:
      "[P1 product surfaces]/Event Success strict coverage/Defaults panel folded states",
)
Widget eventSuccessStrictEventSuccessDefaultsPanel(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.defaults,
    componentName: "EventSuccessDefaultsSection",
  );
}
