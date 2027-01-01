import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/widgets/create_plan_step_sheet.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const step = EventItineraryItem(
    id: 'stop1',
    kind: EventItineraryKind.stop,
    offsetMinutes: 5,
    durationMinutes: 10,
    title: 'Water stop',
    routeDistanceMeters: 1000,
  );

  final event = EventDraft(
    id: 'draft-1',
    organizerId: 'organizer-1',
    savedAt: DateTime(2026),
    eventLocalDate: '2026-10-27',
    eventLocalStartTime: '18:00',
    durationMinutes: 120,
  );

  Future<void> pump(
    WidgetTester tester, {
    required ValueChanged<EventItineraryItem> onDone,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var current = step;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            // The screen picks the place and hands the step back, as the
            // edit screen does.
            child: StatefulBuilder(
              builder: (context, setState) => CreatePlanStepSheet(
                step: current,
                isNew: false,
                event: event,
                onDone: onDone,
                onRemove: () {},
                onPickPlace: (draft) => setState(
                  () => current = draft.copyWith(
                    location: const EventMeetingLocation(
                      name: 'Harbour steps',
                      latitude: 19.07,
                      longitude: 72.82,
                    ),
                  ),
                ),
                showRouteDistance: true,
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  Future<void> done(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('create-plan-step-done'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  testWidgets('editing keeps the route distance and can clear it', (
    tester,
  ) async {
    EventItineraryItem? result;
    await pump(tester, onDone: (item) => result = item);

    await done(tester);
    expect(result!.routeDistanceMeters, 1000);
    expect(result!.offsetMinutes, 5);
    expect(result!.kind, EventItineraryKind.stop);

    final field = find.descendant(
      of: find.byKey(const ValueKey('event-itinerary-route-distance')),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, '');
    await done(tester);
    expect(result!.routeDistanceMeters, isNull);
  });

  testWidgets('when a step begins reads after the start, and zero is the '
      'start', (tester) async {
    EventItineraryItem? result;
    await pump(tester, onDone: (item) => result = item);

    final field = find.byKey(CreateEventFormKeys.itineraryOffset);
    await tester.ensureVisible(field);
    expect(
      find.descendant(of: field, matching: find.text('5 min after the start')),
      findsOneWidget,
    );
    await tester.tap(field);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('At the start'));
    await pumpFeatureUi(tester);
    await done(tester);
    expect(result!.offsetMinutes, 0);
  });

  testWidgets('a step begins at any fifth minute up to the event’s end, and '
      'each is found by its minutes or the clock', (tester) async {
    EventItineraryItem? result;
    await pump(tester, onDone: (item) => result = item);
    final field = find.byKey(CreateEventFormKeys.itineraryOffset);
    final options = tester.widget<CatchChoiceField<int>>(field).options;
    expect(options.map((option) => option.value), [
      for (var minutes = 0; minutes <= 120; minutes += 5) minutes,
    ]);

    await tester.ensureVisible(field);
    await tester.tap(field);
    await pumpFeatureUi(tester);
    final search = find.descendant(
      of: find.byType(CatchSearchField),
      matching: find.byType(TextField),
    );
    for (final typed in ['70', '7:10']) {
      await tester.enterText(search, typed);
      await pumpFeatureUi(tester);
      expect(find.text('70 min after the start'), findsOneWidget);
    }
    await tester.tap(find.text('70 min after the start'));
    await pumpFeatureUi(tester);
    await done(tester);
    expect(result!.offsetMinutes, 70);
  });

  testWidgets('a step can take its own place', (tester) async {
    EventItineraryItem? result;
    await pump(tester, onDone: (item) => result = item);

    final place = find.byKey(const ValueKey('create-plan-step-place'));
    await tester.ensureVisible(place);
    await tester.tap(place);
    await pumpFeatureUi(tester);
    await done(tester);

    expect(result!.location?.name, 'Harbour steps');

    final remove = find.text('Remove');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await pumpFeatureUi(tester);
    await done(tester);
    expect(result!.location, isNull);
    expect(remove, findsNothing);
  });

  testWidgets('the kind of step is picked from a list', (tester) async {
    EventItineraryItem? result;
    await pump(tester, onDone: (item) => result = item);
    final kind = find.byKey(const ValueKey('create-plan-step-kind'));
    await tester.ensureVisible(kind);
    await tester.tap(kind);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Break'));
    await pumpFeatureUi(tester);
    await done(tester);
    expect(result!.kind, EventItineraryKind.breakTime);
  });
}
