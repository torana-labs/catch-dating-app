import 'package:catch_pages/event/event_entry_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_workspace/events/event_entry_use_cases.dart';

void main() {
  for (final (name, build) in [
    ('states', eventEntrySectionStates),
    ('name sheet', eventEntryNameSheet),
    ('live surface', eventEntrySurface),
  ]) {
    testWidgets('the pair and team $name preview draws', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(builder: build),
        ),
      );
      await pumpFeatureUi(tester);
      expect(tester.takeException(), isNull);
      expect(
        find.byType(
          name == 'name sheet' ? EventEntryNameSheet : EventEntrySection,
        ),
        findsWidgets,
      );
    });
  }
}
