import 'dart:async';

import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_bookings/data/event_staff_presence_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_events/data/event_runtime_claim_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/data/read_models/host_event_summary_reads.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_insights/data/host_today_preference_repository.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/data/event_assistance_deliveries_repository.dart';
import 'package:catch_live/data/event_success_presence_reads.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_cases_page.dart';
import 'package:catch_live/domain/event_assistance_deliveries_page.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_organizers/data/organizer_entitlement_repository.dart';
import 'package:catch_organizers/data/organizer_journey_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_cases_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_deliveries_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart' show Fake;

import 'door_capture.dart' show CaptureHostAttendanceOutboxStore;

/// What the reads beside a screen's subject answer when a capture says
/// nothing about them: the host is signed in, and has no plan, invites,
/// drafts, claims or helpers.
///
/// Without an answer the read fails, and the app says that some of the screen
/// didn't load. A read that is a screen's subject does not belong here: a
/// capture that forgets it has to fail.
List<Override> _quietReads() => [
  firebaseAuthProvider.overrideWithValue(
    MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: HostOperationsFixtures.hostUid),
    ),
  ),
  onDeviceStorageProvider.overrideWithValue(
    () async => MemoryCommandJournalStorage(),
  ),
  hostTodayPreferenceRepositoryProvider.overrideWithValue(const _NoSetup()),
  organizerEntitlementStreamProvider.overrideWith(
    (ref, organizerId) => Stream.value(
      OrganizerEntitlement(organizerId: organizerId, hasWeddingsPlan: false),
    ),
  ),
  hostOrganizerBillingStatusStreamProvider.overrideWith(
    (ref, organizerId) => Stream.value(
      const HostOrganizerBillingStatus(
        trial: HostTrialStatus(
          state: HostTrialState.none,
          startsAt: null,
          endsAt: null,
          daysLeft: null,
        ),
      ),
    ),
  ),
  myProgramStaffInvitesProvider.overrideWith((ref) => Stream.value(const [])),
  hostWorkAssignmentsProvider.overrideWith((ref) => const Stream.empty()),
  organizerJourneysProvider.overrideWith(
    (ref, organizerId) => Stream.value(const []),
  ),
  hostEventDraftsProvider.overrideWith(
    (ref, request) =>
        Stream.value(const HostEventDraftWindow(events: [], hasMore: false)),
  ),
  managerEventSetupDefaultsViewProvider.overrideWith(
    (ref, organizerId) => Stream.value(
      ManagerEventSetupDefaultsView(
        organizerId: organizerId,
        sourceCoverage: ManagerEventSetupDefaultsCoverage.complete,
      ),
    ),
  ),
  watchOrganizerEventVenuesProvider.overrideWith(
    (ref, organizerId) => Stream.value(const []),
  ),
  watchPendingEventRuntimeClaimsProvider.overrideWith(
    (ref, eventId) => Stream.value(const []),
  ),
  hostAttendanceOutboxProvider.overrideWithValue(
    HostAttendanceOutbox(CaptureHostAttendanceOutboxStore(), _NoAttendance()),
  ),
  eventStaffPresenceRepositoryProvider.overrideWithValue(_NoHelpers()),
  watchOrganizersHostedByProvider.overrideWith(
    (ref, uid) => Stream.value([HostOperationsFixtures.primaryOrganizer]),
  ),
  watchOrganizersOwnedByProvider.overrideWith(
    (ref, uid) => Stream.value([HostOperationsFixtures.primaryOrganizer]),
  ),
  watchOrganizerAccessProvider.overrideWith(
    (ref, organizerId) => Stream.value(const OrganizerAccess()),
  ),
  hostOwnEventStaffGrantProvider.overrideWith(
    (ref, request) => Stream.value(null),
  ),
  watchEventSuccessPlanProvider.overrideWith(
    (ref, eventId) => Stream.value(null),
  ),
  hostEventRosterInsightsProvider.overrideWith(
    (ref, eventId) => Stream.value(HostEventRosterInsights.missing(eventId)),
  ),
  hostSavedAudienceFilterOptionsStreamProvider.overrideWith(
    (ref, organizerId) =>
        Stream.value(const HostSavedAudienceFilterOptions.empty()),
  ),
  hostDuplicateReviewPagesProvider.overrideWith2((_) => _NoDuplicates()),
];

/// What a live room answers when its capture is about the room alone: nobody
/// has scored, been moved, arrived late or asked for help.
List<Override> quietLiveRoomReads() => [
  watchEventSuccessStandingsProvider.overrideWith(
    (ref, eventId) => Stream.value(null),
  ),
  watchEventSuccessRotationDraftsProvider.overrideWith(
    (ref, eventId) => Stream.value(const []),
  ),
  eventSuccessPresenceHeartbeatsProvider.overrideWith(
    (ref, request) => Stream.value(const []),
  ),
  eventSuccessLateArrivalPlacementsProvider.overrideWith(
    (ref, request) => Stream.value(const []),
  ),
  eventAssistanceCasesRepositoryProvider.overrideWithValue(_NoCases()),
  eventAssistanceDeliveriesRepositoryProvider.overrideWithValue(
    _NoDeliveries(),
  ),
];

/// A host who said they need no setup steps.
final class _NoSetup implements HostTodayPreferenceRepository {
  const _NoSetup();

  @override
  Future<HostTodayPreference> load(HostTodayPreferenceScope scope) async =>
      const HostTodayPreference.skipped();

  @override
  Future<void> save(
    HostTodayPreferenceScope scope,
    HostTodayPreference preference,
  ) async {}
}

/// Nobody else at the door; the host's own sign that they are there arrives.
final class _NoHelpers extends Fake implements EventStaffPresenceRepository {
  @override
  Stream<List<EventStaffPresence>> watchForEvent(String eventId) =>
      Stream.value(const []);

  @override
  Future<void> heartbeat(String eventId) async {}
}

/// Nobody asked for help and every message arrived.
final class _NoCases extends Fake implements EventAssistanceCasesRepository {
  @override
  Stream<EventAssistanceCasesPage> watchPage(
    EventAssistanceCaseQuery query, {
    required String actorUid,
  }) => Stream.value(casesPage(query: query, rows: const []));
}

final class _NoDeliveries extends Fake
    implements EventAssistanceDeliveriesRepository {
  @override
  Stream<EventAssistanceDeliveriesPage> watchPage(
    EventAssistanceDeliveryQuery query,
  ) => Stream.value(deliveryPage(query: query, rows: const []));
}

/// Nobody is checked in from this phone.
final class _NoAttendance extends Fake implements HostAttendanceMutator {}

final class _NoDuplicates extends HostDuplicateReviewPages {
  @override
  Stream<HostDuplicateReview> build(String organizerId) => Stream.value(
    const HostDuplicateReview(open: [], marked: [], hasMore: false),
  );
}

/// [entry] with [_quietReads] behind its own answers, which always win.
ScreenCaptureEntry withQuietReads(ScreenCaptureEntry entry) =>
    entry.withAnswersBehind(_quietReads());
