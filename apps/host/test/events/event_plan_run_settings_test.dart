import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/events/event_plan_controller.dart';
import 'package:catch_host_app/events/event_plan_screen.dart';
import 'package:catch_host_app/live/assistance/widgets/event_run_settings_editor.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';

class _Plans extends Fake implements EventSuccessRepository {
  EventSuccessPlan? saved;
  (Set<EventRunMessage>, bool)? guestOptions;
  final guestPhotos = <bool>[];

  /// Holds a change of the guest options until the test lets it go.
  Completer<void>? gate;

  @override
  Future<void> savePlan(
    EventSuccessPlan plan, {
    required DateTime expectedUpdatedAt,
  }) async => saved = plan;

  @override
  Future<void> saveGuestOptions({
    required String eventId,
    required Set<EventRunMessage> messages,
    required bool guestPhotos,
  }) async {
    this.guestPhotos.add(guestPhotos);
    await gate?.future;
    guestOptions = (messages, guestPhotos);
  }
}

Future<_Plans> _pump(WidgetTester tester, {bool editable = true}) async {
  tester.view.physicalSize = const Size(390, 5000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final plans = _Plans();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('host-1')),
        eventSuccessRepositoryProvider.overrideWithValue(plans),
        hostEventPlanControllerProvider(
          eventsRequest,
        ).overrideWithValue(planReady(editable: editable)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CatchRoot(
          child: HostEventPlanScreen(request: eventsRequest),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return plans;
}

Finder _switch(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(CatchToggleInput),
);

void main() {
  testWidgets('how the event runs is saved with the plan', (tester) async {
    final plans = await _pump(tester);
    final knockout = find.byKey(
      ValueKey<String>('event-run-style-${EventRunStyle.knockout.name}'),
    );
    await tester.tap(knockout);
    await tester.pump();
    expect(plans.saved, isNull);

    await tester.tap(find.text('Save the plan'));
    await pumpFeatureUi(tester);
    expect(plans.saved?.progression?.kind, EventProgressionKind.knockout);
    expect(plans.saved?.result?.kind, EventResultKind.match);
    expect(plans.saved?.eventId, tonightEvent.id);
  });

  testWidgets('guests can be let to add photos after they booked', (
    tester,
  ) async {
    final plans = await _pump(tester, editable: false);
    // How it runs is settled once guests book.
    expect(find.byType(EventRunSettingsEditor), findsNothing);

    await tester.tap(_switch('host-event-guest-photos'));
    await pumpFeatureUi(tester);
    expect(plans.guestOptions?.$1, isEmpty);
    expect(plans.guestOptions?.$2, isTrue);
    expect(plans.saved, isNull);
  });

  testWidgets('a switch turned back while it saves ends turned back', (
    tester,
  ) async {
    final plans = await _pump(tester);
    plans.gate = Completer<void>();
    final photos = _switch('host-event-guest-photos');
    bool shownOn() => tester
        .widget<CatchSettingRow>(
          find.byKey(const ValueKey('host-event-guest-photos')),
        )
        .value!;
    await tester.tap(photos);
    await tester.pump();
    expect(shownOn(), isTrue);
    await tester.tap(photos);
    await tester.pump();
    expect(shownOn(), isFalse);
    expect(plans.guestPhotos, [true]);
    plans.gate!.complete();
    await pumpFeatureUi(tester);
    expect(plans.guestPhotos, [true, false]);
    expect(plans.guestOptions?.$2, isFalse);
  });

  testWidgets('messages to guests stay out until they are turned on', (
    tester,
  ) async {
    await _pump(tester);
    expect(eventRunMessagesOffered, isFalse);
    expect(find.text('Tell them the results'), findsNothing);
  });
}
