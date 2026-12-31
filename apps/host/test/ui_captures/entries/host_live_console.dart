// Marketing capture `host_live_console`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_host_app/live/assistance/event_success_presence_summary_provider.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/data/event_assistance_deliveries_repository.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_cases_page.dart';
import 'package:catch_live/domain/event_assistance_deliveries_page.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_live/domain/event_success_presence.dart';
import 'package:catch_test_support/event_success/event_assistance_cases_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_deliveries_fixtures.dart';
import 'package:catch_test_support/ui_captures/fixtures/sales_demo_synthetic_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_organizer.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared/marketing_host_live.dart';

final hostLiveConsoleCapture = ScreenCaptureEntry(
  id: 'host_live_console',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.iphone17Pro,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.liveConsole'],
  providerOverrides: [
    ...marketingHostManageOverrides(marketingHostLiveEvent),
    ..._needsOverrides(),
  ],
  builder: (context) => HostLiveScreen(
    organizer: marketingHostOrganizer,
    event: marketingHostLiveEvent,
    onBack: () {},
    onOpenGuests: () {},
    now: hostMarketingIndiaScenario.clock('live'),
  ),
);

/// What needs the host now: one guest asked for help four minutes ago, no
/// message is stuck and nobody has gone quiet.
List<Object> _needsOverrides() => [
  eventAssistanceCasesRepositoryProvider.overrideWithValue(_Cases()),
  eventAssistanceDeliveriesRepositoryProvider.overrideWithValue(_Deliveries()),
  eventSuccessPresenceSummaryProvider(
    organizerId: marketingHostLiveEvent.organizerId,
    eventId: marketingHostLiveEvent.id,
    eventStartMillis: marketingHostLiveEvent.startTime.millisecondsSinceEpoch,
  ).overrideWithValue(
    const AsyncData(
      EventSuccessPresenceSummary(
        liveControlRevision: 1,
        nextRoundIndex: 0,
        policy: EventSuccessPresencePolicy(
          heartbeatIntervalSeconds: 30,
          presentWindowSeconds: 90,
          likelyDepartedAfterSeconds: 300,
        ),
        entries: [],
        lateArrivals: [],
      ),
    ),
  ),
];

class _Cases extends Fake implements EventAssistanceCasesRepository {
  @override
  Stream<EventAssistanceCasesPage> watchPage(
    EventAssistanceCaseQuery query, {
    required String actorUid,
  }) {
    final now = hostMarketingIndiaScenario.clock('live');
    return Stream.value(
      casesPage(
        query: query,
        rows: [
          caseRow()
            ..['displayName'] = marketingHostLiveAttendees.first.displayName
            ..['receivedAt'] = now
                .subtract(const Duration(minutes: 4))
                .millisecondsSinceEpoch,
        ],
        evaluatedAt: now.millisecondsSinceEpoch,
      ),
    );
  }
}

class _Deliveries extends Fake implements EventAssistanceDeliveriesRepository {
  @override
  Stream<EventAssistanceDeliveriesPage> watchPage(
    EventAssistanceDeliveryQuery query,
  ) => Stream.value(deliveryPage(query: query, rows: const []));
}
