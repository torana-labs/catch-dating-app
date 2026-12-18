// Create-event steps for app-shell journeys. They drive the Host create
// flow, so they sit with the Host journeys rather than in the shared harness,
// which names neither app.
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/events/location_picker_screen.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:catch_test_support/app_shell/app_shell_workflow_steps.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

Future<void> submitValidEvent(WidgetTester tester) async {
  await fillCreateEventBasicsStep(tester);
  await tapCatchButton(tester, 'Next');

  await enterCreateEventText(
    tester,
    CreateEventFormKeys.meetingPoint,
    'Bandra Fort',
  );
  await pickCreateEventMapPoint(tester);
  await enterCreateEventText(
    tester,
    CreateEventFormKeys.locationDetails,
    'Meet at the gate',
  );
  await tapCatchButton(tester, 'Next');

  await pickFutureEventDate(tester);
  await acceptInitialEventTime(tester);
  await tapCatchButton(tester, 'Next');

  await enterCreateEventText(tester, CreateEventFormKeys.capacity, '18');
  await enterCreateEventText(tester, CreateEventFormKeys.price, '249.5');
  await enterCreateEventText(tester, CreateEventFormKeys.minAge, '21');
  await enterCreateEventText(tester, CreateEventFormKeys.maxAge, '35');
  await tapCatchButton(tester, 'Next');
  await tapCatchButton(tester, 'Schedule event');
}

Future<void> fillCreateEventBasicsStep(WidgetTester tester) async {
  await enterCreateEventText(tester, CreateEventFormKeys.distance, '7.5');
  await tester.tap(find.text('Moderate'));
  await enterCreateEventText(
    tester,
    CreateEventFormKeys.description,
    'Social pacing with a coffee stop.',
  );
  await pumpAppShellFrames(tester);
}

Future<void> pickCreateEventMapPoint(WidgetTester tester) async {
  await tester.tap(find.byKey(CreateEventFormKeys.mapPicker));
  await pumpAppShellFrames(tester);

  const selectedPoint = LocationCoordinate(19.12345, 72.98765);
  final pickerContext = tester.element(find.byType(LocationPickerScreen));
  Navigator.of(pickerContext).pop(
    const LocationPickerResult(
      coordinate: selectedPoint,
      name: 'Bandra Fort',
      address: 'Bandra Fort',
    ),
  );
  await pumpAppShellFrames(tester);
}

Future<void> pickFutureEventDate(WidgetTester tester) async {
  await tester.tap(find.byKey(CreateEventFormKeys.datePicker));
  await pumpAppShellFrames(tester);
  await tester.tap(findByTooltip('Next month'));
  await pumpAppShellFrames(tester);
  await tester.tap(find.text('1').hitTestable());
  await pumpAppShellFrames(tester);
  await tester.tap(find.text('OK'));
  await pumpAppShellFrames(tester);
}

Future<void> acceptInitialEventTime(WidgetTester tester) async {
  await tester.tap(find.byKey(CreateEventFormKeys.timePicker));
  await pumpAppShellFrames(tester);
  await tester.tap(find.text('OK'));
  await pumpAppShellFrames(tester);
}

Future<void> enterCreateEventText(
  WidgetTester tester,
  Key fieldKey,
  String text,
) async {
  await tester.enterText(
    find.descendant(of: find.byKey(fieldKey), matching: find.byType(TextField)),
    text,
  );
}
