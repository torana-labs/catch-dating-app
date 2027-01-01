// The Host half of the screen capture catalog: every capture that renders
// Host app code. tool/ui_capture/run_captures.mjs runs these through
// host_capture_runner_test.dart; guest and shared-page captures stay in
// ../catalog/screen_capture_catalog.dart.
import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_crm_summary.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_filter_options.dart';
import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_participation_roster.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/event_private_access.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_formats/domain/event_success_playbooks/modules.dart';
import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_editor_screen.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_plan_body.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/create/create_share_screen.dart';
import 'package:catch_host_app/create/create_whats_left_screen.dart';
import 'package:catch_host_app/create/edit_event_route_screen.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/widgets/create_calendar_sheet.dart';
import 'package:catch_host_app/create/widgets/create_step_layout.dart';
import 'package:catch_host_app/door/door_scan_screen.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_host_app/events/events_controller.dart'
    show HostEventsRequest, hostEventsControllerProvider;
import 'package:catch_host_app/events/events_menu.dart';
import 'package:catch_host_app/events/events_screen.dart'
    show HostEventsTabScreen;
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/events/location_picker_screen.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/forms/form_automations_screen.dart';
import 'package:catch_host_app/forms/form_preview_screen.dart';
import 'package:catch_host_app/forms/form_questions_screen.dart';
import 'package:catch_host_app/forms/form_screen.dart';
import 'package:catch_host_app/forms/form_settings_screen.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/host_platform_app.dart';
import 'package:catch_host_app/insights/host_event_report_screen.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_host_app/insights/host_insights_screen.dart';
import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_host_app/insights/host_photos_ready_controller.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_entry_view_model.dart';
import 'package:catch_host_app/live/rehearsal/host_event_rehearsal_start_screen.dart';
import 'package:catch_host_app/onboarding/create_organizer_controller.dart';
import 'package:catch_host_app/onboarding/create_organizer_draft_controller.dart';
import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/host_profile_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_switcher_sheet.dart';
import 'package:catch_host_app/organizer/team/host_team_management_controller.dart';
import 'package:catch_host_app/people/add_person_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_preference.dart';
import 'package:catch_live/domain/event_success_wingman_request.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_pages/event/photos/event_photos_controller.dart';
import 'package:catch_pages/event/photos/event_photos_state.dart';
import 'package:catch_pages/startup/splash_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/design_fixtures/matches_chat_surface_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/fixtures/host_audience_journey_fixture.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_viewer.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/shared/member_discovery_fixtures.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show
        AsyncData,
        AsyncError,
        AsyncLoading,
        AsyncValue,
        ConsumerState,
        ConsumerStatefulWidget;
import 'package:flutter_test/flutter_test.dart'
    show Fake, WidgetTester, expect, find, findsOneWidget;
import 'package:material_ui/material_ui.dart';

import '../support/events/event_membership_rules_fixture.dart';
import '../support/events/events_fixtures.dart' as events_fixtures;
import '../support/forms/forms_captures.dart';
import '../support/forms/forms_fixtures.dart' show formAnalytics;
import '../support/live/formats_captures.dart';
import '../support/live/live_captures.dart';
import '../support/onboarding/onboarding_captures.dart';
import '../support/organizer/organizer_captures.dart';
import '../support/organizer/organizer_fixtures.dart';
import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';
import '../support/programs/planner_captures.dart';
import '../support/programs/staff_captures.dart';
import 'entries/host_advocates_phone.dart';
import 'entries/host_application_detail.dart';
import 'entries/host_application_sort.dart';
import 'entries/host_application_supper.dart';
import 'entries/host_assistance_setup.dart';
import 'entries/host_assistance_sheets.dart';
import 'entries/host_automations_phone.dart';
import 'entries/host_campaign_form.dart';
import 'entries/host_campaign_phone.dart';
import 'entries/host_chat_pages.dart';
import 'entries/host_conversation_phone.dart';
import 'entries/host_crawl_sweep.dart';
import 'entries/host_create_brands.dart';
import 'entries/host_create_colleges.dart';
import 'entries/host_create_communities.dart';
import 'entries/host_create_creators.dart';
import 'entries/host_create_first_event.dart';
import 'entries/host_create_nightlife.dart';
import 'entries/host_create_outdoors.dart';
import 'entries/host_create_racket_sports.dart';
import 'entries/host_create_runs.dart';
import 'entries/host_create_studios.dart';
import 'entries/host_create_suppers.dart';
import 'entries/host_create_teams.dart';
import 'entries/host_create_venues.dart';
import 'entries/host_create_workshops.dart';
import 'entries/host_door_arriving.dart';
import 'entries/host_door_arriving_new_guest_fragment.dart';
import 'entries/host_door_arriving_regular_fragment.dart';
import 'entries/host_door_crawl.dart';
import 'entries/host_door_in.dart';
import 'entries/host_door_offline_phone.dart';
import 'entries/host_door_payment.dart';
import 'entries/host_door_run.dart';
import 'entries/host_door_staff_phone.dart';
import 'entries/host_door_supper.dart';
import 'entries/host_door_workshop.dart';
import 'entries/host_duplicates_phone.dart';
import 'entries/host_event_edit_changes.dart';
import 'entries/host_event_pages.dart';
import 'entries/host_event_requests.dart';
import 'entries/host_event_share_links.dart';
import 'entries/host_event_share_links_whatsapp_fragment.dart';
import 'entries/host_events_community.dart';
import 'entries/host_form_responses_new_fragment.dart';
import 'entries/host_formats_courts_court_fragment.dart';
import 'entries/host_formats_courts_phone.dart';
import 'entries/host_formats_courts_setup_phone.dart';
import 'entries/host_formats_courts_sitting_out_fragment.dart';
import 'entries/host_formats_crawl_change_phone.dart';
import 'entries/host_formats_crawl_move_map_fragment.dart';
import 'entries/host_formats_crawl_move_message_fragment.dart';
import 'entries/host_formats_crawl_move_phone.dart';
import 'entries/host_formats_crawl_phone.dart';
import 'entries/host_formats_mix_phone.dart';
import 'entries/host_formats_pods_chatty_fragment.dart';
import 'entries/host_formats_pods_needs_pod_fragment.dart';
import 'entries/host_formats_pods_phone.dart';
import 'entries/host_formats_rules_consent_fragment.dart';
import 'entries/host_formats_rules_first_time_fragment.dart';
import 'entries/host_formats_rules_phone.dart';
import 'entries/host_groups_back_run.dart';
import 'entries/host_groups_back_trek.dart';
import 'entries/host_guest_list_sheets.dart';
import 'entries/host_home_dashboard.dart';
import 'entries/host_insights_phone.dart';
import 'entries/host_live_console.dart';
import 'entries/host_live_needs_phone.dart';
import 'entries/host_live_now_tablet.dart';
import 'entries/host_live_phone_colleges.dart';
import 'entries/host_live_phone_communities.dart';
import 'entries/host_live_phone_creators.dart';
import 'entries/host_live_phone_facilities.dart';
import 'entries/host_live_phone_outdoors.dart';
import 'entries/host_live_phone_quiz.dart';
import 'entries/host_live_phone_racket_sports.dart';
import 'entries/host_live_phone_runs.dart';
import 'entries/host_live_phone_studios.dart';
import 'entries/host_live_phone_suppers.dart';
import 'entries/host_live_phone_teams.dart';
import 'entries/host_live_phone_workshops.dart';
import 'entries/host_live_scores_phone.dart';
import 'entries/host_live_scores_standings_fragment.dart';
import 'entries/host_live_scores_team_fragment.dart';
import 'entries/host_live_scores_third_team_fragment.dart';
import 'entries/host_lodging_pages.dart';
import 'entries/host_matches_pages.dart';
import 'entries/host_mix_teams.dart';
import 'entries/host_offsite_arrivals.dart';
import 'entries/host_offsite_hotel_desk.dart';
import 'entries/host_onboarding_states.dart';
import 'entries/host_organizer_agents.dart';
import 'entries/host_organizer_memberships.dart';
import 'entries/host_organizer_pages.dart';
import 'entries/host_organizer_payments_phone.dart';
import 'entries/host_organizer_tab_states.dart';
import 'entries/host_organizer_team_access.dart';
import 'entries/host_organizer_team_phone.dart';
import 'entries/host_people_drifting_fragment.dart';
import 'entries/host_people_offer_pages.dart';
import 'entries/host_people_phone.dart';
import 'entries/host_people_regular_fragment.dart';
import 'entries/host_person_phone.dart';
import 'entries/host_personal_message_phone.dart';
import 'entries/host_post_event_report.dart';
import 'entries/host_post_event_report_more.dart';
import 'entries/host_program_sheets.dart';
import 'entries/host_programme_guests_desktop.dart';
import 'entries/host_programme_inbox_phone.dart';
import 'entries/host_programme_live_board_desktop.dart';
import 'entries/host_programme_message_phone.dart';
import 'entries/host_programme_reconcile_desktop.dart';
import 'entries/host_programme_rooms_desktop.dart';
import 'entries/host_rehearsal_phone.dart';
import 'entries/host_rehearsal_sheets.dart';
import 'entries/host_report_courts.dart';
import 'entries/host_report_run.dart';
import 'entries/host_report_supper.dart';
import 'entries/host_response_committee.dart';
import 'entries/host_response_phone.dart';
import 'entries/host_response_trek.dart';
import 'entries/host_response_workshop.dart';
import 'entries/host_responses_committee.dart';
import 'entries/host_responses_phone.dart';
import 'entries/host_reviews_phone.dart';
import 'entries/host_rules_quiz.dart';
import 'entries/host_rules_supper.dart';
import 'entries/host_rules_teams.dart';
import 'entries/host_seating_supper.dart';
import 'entries/host_series_dates.dart';
import 'entries/host_sheets.dart';
import 'entries/host_staff_arrivals_phone.dart';
import 'entries/host_staff_departures_phone.dart';
import 'entries/host_staff_door_phone.dart';
import 'entries/host_staff_pages.dart';
import 'entries/host_state_pages.dart';
import 'entries/host_today_needs_you_fragment.dart';
import 'entries/host_waitlist_phone.dart';
import 'entries/host_work_pages.dart';
import 'shared/door_capture.dart';
import 'shared/host_insights_capture.dart';
import 'shared/host_live_capture.dart';
import 'shared/host_quiet_reads.dart';
import 'shared/host_routed_shell_capture.dart';

export 'package:catch_test_support/ui_captures/screen_capture_entry.dart';

part 'host_audience_capture_fixtures.dart';

/// Event scenes (a social run, a rooftop social, a long dinner table, a
/// pickleball doubles game) for photos a host shares after an event.
const _eventScenePhotoAssetPaths = [
  'assets/fixtures/event_social_run.jpg',
  'assets/fixtures/event_rooftop_social.jpg',
  'assets/fixtures/event_dinner_table.jpg',
  'assets/fixtures/event_pickleball.jpg',
];

const _eventScenePhotoAssetImages = [
  AssetImage('assets/fixtures/event_social_run.jpg'),
  AssetImage('assets/fixtures/event_rooftop_social.jpg'),
  AssetImage('assets/fixtures/event_dinner_table.jpg'),
  AssetImage('assets/fixtures/event_pickleball.jpg'),
];

const _eventScenePhotoSizes = [
  (1200, 675),
  (1200, 668),
  (1200, 900),
  (1200, 900),
];

final _captureNow = DateTime(2026, 5, 31, 9);

final _dashboardHostOrganizer = captureFixtures.hostDemoOrganizer();

final _dashboardHostEvent = captureFixtures.hostDemoEvent(
  role: 'hostEventSetup',
  organizer: _dashboardHostOrganizer,
);

final _dashboardEditableHostEvent = _dashboardHostEvent.copyWith(
  id: 'event-host-editable',
  startTime: DateTime(2030, 7, 2, 18, 30),
  endTime: DateTime(2030, 7, 2, 20),
  bookedCount: 0,
  waitlistedCount: 0,
  checkedInCount: 0,
);

final _dashboardScheduleLockedHostEvent = _dashboardHostEvent.copyWith(
  id: 'event-host-schedule-locked',
  bookedCount: 1,
);

final _dashboardPrivateAccessHostEvent = _dashboardEditableHostEvent.copyWith(
  id: 'event-host-private-access',
  capacityLimit: 12,
  priceInPaise: 0,
  eventPolicy: EventPolicyBundle.inviteOnlyEvent(
    capacityLimit: 12,
    basePriceInPaise: 0,
    inviteCodeHint: 'SEAFACE',
  ),
);

final _dashboardValidationHostEvent = _dashboardEditableHostEvent.copyWith(
  id: 'event-host-validation',
  meetingPoint: '',
  meetingLocation: const EventMeetingLocation(
    name: '',
    address: 'Carter Road, Bandra West',
    placeId: 'capture-carter-road-empty-label',
    latitude: 19.0706,
    longitude: 72.8223,
    notes: 'Meet by the sea-facing steps',
  ),
  startingPointLat: 19.0706,
  startingPointLng: 72.8223,
  distanceKm: 0,
);

final _dashboardPinnedLocationHostEvent = _dashboardEditableHostEvent.copyWith(
  id: 'event-host-pinned-location',
  meetingPoint: 'Carter Road Amphitheatre',
  meetingLocation: const EventMeetingLocation(
    name: 'Carter Road Amphitheatre',
    address: 'Carter Road, Bandra West',
    placeId: 'capture-carter-road',
    latitude: 19.0706,
    longitude: 72.8223,
    notes: 'Meet by the sea-facing steps',
  ),
  startingPointLat: 19.0706,
  startingPointLng: 72.8223,
  locationDetails: 'Meet by the sea-facing steps',
);

final _dashboardCancelledHostEvent = _dashboardEditableHostEvent.copyWith(
  id: 'event-host-cancelled',
  status: EventLifecycleStatus.cancelled,
  cancelledAt: _captureNow.subtract(const Duration(hours: 2)),
  cancellationReason: 'Capture cancellation.',
);

// Today on the system: tonight, what needs the host, the week and the last
// thirty days, on a Tuesday evening before doors.
final _hostTodayNow = DateTime(2026, 10, 27, 17, 40);

final _hostTodayWeek = [
  HostOperationsFixtures.event(
    id: 'design-today-run',
    organizer: hostTodayOrganizer,
    start: DateTime(2026, 11, 1, 6, 30),
    bookedCount: 32,
    capacityLimit: 40,
    meetingPoint: 'Carter Road Promenade',
  ).copyWith(name: 'Salt Air Social Run'),
  HostOperationsFixtures.event(
    id: 'design-today-supper',
    organizer: hostTodayOrganizer,
    start: DateTime(2026, 10, 29, 20),
    bookedCount: 14,
    capacityLimit: 14,
    activityKind: ActivityKind.dinner,
    meetingPoint: 'The Long Table, Khar',
  ).copyWith(name: 'Long Table Supper'),
  HostOperationsFixtures.event(
    id: 'design-today-ladder',
    organizer: hostTodayOrganizer,
    start: DateTime(2026, 11, 2, 7),
    bookedCount: 9,
    capacityLimit: 16,
    activityKind: ActivityKind.pickleball,
    meetingPoint: 'Otters Club Courts',
  ).copyWith(name: 'Pickleball Ladder'),
];

HostAttentionItem _hostTodayAttention(
  String id,
  HostAttentionKind kind,
  HostAttentionUrgency urgency, {
  required int count,
  required DateTime dueAt,
}) => HostAttentionItem(
  id: 'design-today-$id',
  kind: kind,
  scope: HostAttentionScope.event,
  sourceOwner: HostAttentionSourceOwner.events,
  sourceId: hostTodayTonight.id,
  sourceRevision: 'capture-$id',
  eventId: hostTodayTonight.id,
  status: HostAttentionStatus.open,
  consequence: HostAttentionConsequence.risksGuestExperience,
  blocking: false,
  urgency: urgency,
  destination: HostAttentionDestination(
    route: HostAttentionDestinationRoute.hostEventManage,
    section: 'guests',
    eventId: hostTodayTonight.id,
  ),
  context: HostAttentionContext(
    eventName: hostTodayTonight.title,
    count: count,
  ),
  dedupeKey: '${kind.name}:${hostTodayTonight.id}',
  policyVersion: 1,
  resolutionVersion: 1,
  assignedHostUid: null,
  openedAt: _hostTodayNow.subtract(const Duration(hours: 2)),
  dueAt: dueAt,
  expiresAt: hostTodayTonight.endTime,
);

final _hostTodayAttentionItems = [
  _hostTodayAttention(
    'join',
    HostAttentionKind.eventJoinRequestReview,
    HostAttentionUrgency.immediate,
    count: 2,
    dueAt: DateTime(2026, 10, 27, 18),
  ),
  _hostTodayAttention(
    'waitlist',
    HostAttentionKind.eventWaitlistReview,
    HostAttentionUrgency.soon,
    count: 4,
    dueAt: DateTime(2026, 10, 27, 18, 30),
  ),
  _hostTodayAttention(
    'delivery',
    HostAttentionKind.eventAssistanceDeliveryReview,
    HostAttentionUrgency.upcoming,
    count: 26,
    dueAt: DateTime(2026, 10, 27, 19),
  ),
];

final _hostTodayAttendees = [
  for (final (index, name) in const [
    'Aanya Mehta',
    'Ishaan Sen',
    'Kabir Rao',
  ].indexed)
    EventAttendee(
      id: 'design-today-attendee-$index',
      eventId: hostTodayTonight.id,
      organizerId: hostTodayOrganizer.id,
      displayName: name,
      searchName: name.toLowerCase(),
      source: EventAttendeeSource.catchBooking,
      status: EventAttendeeStatus.registered,
      createdAt: _hostTodayNow.subtract(const Duration(days: 3)),
      updatedAt: _hostTodayNow.subtract(const Duration(days: 3)),
    ),
];

final _hostTodayRoster = HostEventRosterInsights(
  eventId: hostTodayTonight.id,
  organizerId: hostTodayOrganizer.id,
  cutoffAt: hostTodayTonight.startTime,
  sourceCoverage: HostRosterInsightCoverage.exact,
  spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
  rows: [
    for (var index = 0; index < 26; index++)
      HostEventRosterInsight(
        attendeeId: 'design-today-roster-$index',
        contactId: null,
        availability: HostRosterInsightAvailability.ready,
        signals: {
          index < 9
              ? HostRosterInsightSignal.firstTime
              : HostRosterInsightSignal.returning,
        },
        priorAttendedEventCount: index < 9 ? 0 : 2,
        priorExpectedEventCount: index < 9 ? 0 : 2,
        priorNoShowCount: 0,
        lastAttendedAt: null,
        attendanceRate: null,
        catchSpend: const [],
      ),
  ],
  computedAt: _hostTodayNow,
);

List<Object> _hostTodayCaptureOverrides() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [hostTodayOrganizer],
    ownedOrganizers: [hostTodayOrganizer],
    organizerEvents: {
      hostTodayOrganizer.id: AsyncData<List<Event>>([
        hostTodayTonight,
        ..._hostTodayWeek,
      ]),
    },
    attentionByOrganizer: {hostTodayOrganizer.id: _hostTodayAttentionItems},
  ),
  watchEventAttendeesProvider(
    hostTodayTonight.id,
  ).overrideWith((ref) => Stream.value(_hostTodayAttendees)),
  hostEventRosterInsightsProvider(
    hostTodayTonight.id,
  ).overrideWith((ref) => Stream.value(_hostTodayRoster)),
];

// The create flow boards: each step screen with the trivia night from the
// boards, filled as far as that step, and the desktop editor on the basics.
final _createToday = DateTime(2026, 10, 27);

final _createDraft = EventDraft(
  id: 'capture-create-draft',
  organizerId: hostTodayOrganizer.id,
  savedAt: _createToday,
  name: 'Tuesday Trivia Night',
  activityKind: 'pubQuiz',
  interactionModel: 'teamRotations',
  description:
      'Six rounds, teams of four made up on the night. Come alone or bring '
      'friends.',
  eventLocalDate: '2026-10-27',
  eventLocalStartTime: '19:30',
  durationMinutes: 150,
  meetingPoint: 'Harbour Room',
  meetingLocationAddress: 'Chimbai Road, Bandra West',
  locationDetails: 'First floor, ask for Lantern Lane',
  startingPointLat: 19.0596,
  startingPointLng: 72.8295,
  price: '499',
  capacity: '30',
  itinerary: createPlanTemplate(AppLocalizationsEn(), CreateFormat.quiz, 150),
);

/// What a host starts from.
final _emptyDraft = EventDraft(
  id: 'capture-new',
  organizerId: hostTodayOrganizer.id,
  savedAt: _createToday,
);

CreateFlowState _createState(CreateStep step, {EventDraft? draft}) =>
    CreateFlowState(
      organizer: hostTodayOrganizer,
      draft: draft ?? _createDraft,
      step: step,
      eventId: step.index >= CreateStep.tickets.index ? 'capture-event' : null,
      published: step == CreateStep.share,
    );

/// Tuesday evening to Wednesday evening.
final _createMultiDayState = _createState(
  CreateStep.when,
  draft: _createDraft.copyWith(
    durationMinutes: _createDraft.durationMinutes + Duration.minutesPerDay,
  ),
);

void _ignore(Object? _) {}

void _ignoreAges(int _, int _) {}

final _createHandlers = CreateHandlers(
  onBack: () {},
  onNext: () {},
  onFinishLater: () {},
  onStep: _ignore,
  onName: _ignore,
  onFormat: _ignore,
  onDescription: _ignore,
  onDistance: _ignore,
  onPace: _ignore,
  onAddPhoto: () {},
  onDate: _ignore,
  onPickDate: () {},
  onStart: _ignore,
  onEnd: _ignore,
  onMultiDay: _ignore,
  onEndDate: () {},
  onPlace: () {},
  onDirections: _ignore,
  onSellElsewhere: _ignore,
  onPrice: _ignore,
  onPlaces: _ignore,
  policy: const CreatePolicyHandlers(
    onAdmission: _ignore,
    onInviteCode: _ignore,
    onCohortCaps: _ignore,
    onMaxMen: _ignore,
    onMaxWomen: _ignore,
    onDemandPricing: _ignore,
    onDemandStep: _ignore,
    onDemandMax: _ignore,
    onAgeRange: _ignoreAges,
    onCancellationPolicy: _ignore,
  ),
  onIncluded: _ignore,
  onAccessibility: _ignore,
  onTemplate: () {},
  onBlank: () {},
  onEditStep: _ignore,
  onAddStep: () {},
  onCopyLink: () {},
  onDoorPoster: () {},
  onShareLink: () {},
  onDone: () {},
  onPhoto: _ignore,
  onRetryPhotos: () {},
  onNeed: _ignore,
  onDeleteDraft: () {},
);

Widget _createCapture(Widget screen) => CatchRoot(child: screen);

Future<void> _pressCreateControl(WidgetTester tester, String key) async {
  final control = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(control);
  await tester.pump();
  await tester.tap(control);
  await pumpFeatureUi(tester);
}

// The organiser tab, Your page, Payments, Team and Settings on the fixture
// organizer, live on the web with a bill and Razorpay connected.
List<Object> _organizerCaptureOverrides() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [organizerCaptureOrganizer],
    ownedOrganizers: [organizerCaptureOrganizer],
  ),
  ...organizerCaptureOverrides(),
];

Widget _hostTodayCapture() => HostRoutedShellCapture(
  initialLocation: '/host/today',
  activeIndex: 0,
  child: HostTodayScreen(
    initialOrganizerId: hostTodayOrganizer.id,
    now: _hostTodayNow,
  ),
);

// The Events tab the afternoon before Tuesday trivia: tonight and three more
// coming nights, a draft, last Sunday's run and a wedding program, through
// the real Host shell with Events selected.
final _hostEventsOrganizer = HostOperationsFixtures.primaryOrganizer;

List<Object> _hostEventsCaptureOverrides() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_hostEventsOrganizer],
    ownedOrganizers: [_hostEventsOrganizer],
  ),
  hostEventsControllerProvider(
    HostEventsRequest(
      organizerId: _hostEventsOrganizer.id,
      now: events_fixtures.eventsNow,
    ),
  ).overrideWithValue(events_fixtures.eventsReady()),
];

Widget _hostEventsCapture() => HostRoutedShellCapture(
  initialLocation: '/host/events',
  activeIndex: 1,
  child: HostEventsTabScreen(
    initialOrganizerId: _hostEventsOrganizer.id,
    now: events_fixtures.eventsNow,
  ),
);

// The camera stands in as a plain night tile; the sheet is the scan that
// just checked Dev Patel in.
Widget _doorScanCapture() => DoorScanScreen(
  eventId: doorEvent.id,
  checkedIn: 20,
  expected: 26,
  camera: const ColoredBox(color: Colors.black),
  onClose: () {},
  onNext: () {},
  onUndo: () {},
  result: const HostDoorGuest(
    attendeeId: 'design-door-dp',
    name: 'Dev Patel',
    status: HostDoorGuestStatus.checkedIn,
    firstTime: true,
    paidMinor: 99800,
    paidCurrency: 'INR',
  ),
);

// Insights on the system: the last thirty days of a busy organizer, with
// this week still filling.
// The event report the night of a trivia event: who came, what guests said
// and the next Tuesday to bring them back to.
final _hostReportNow = DateTime(2026, 10, 27, 23, 10);

final _hostReportEvent =
    HostOperationsFixtures.event(
      id: 'design-report-trivia',
      organizer: hostTodayOrganizer,
      start: DateTime(2026, 10, 27, 19, 30),
      bookedCount: 24,
      capacityLimit: 30,
      activityKind: ActivityKind.pubQuiz,
      meetingPoint: 'Harbour Room, Bandra West',
    ).copyWith(
      name: 'Tuesday Trivia Night',
      endTime: DateTime(2026, 10, 27, 22, 5),
    );

final _hostReportNext = HostOperationsFixtures.event(
  id: 'design-report-next',
  organizer: hostTodayOrganizer,
  start: DateTime(2026, 11, 3, 19, 30),
  bookedCount: 0,
  capacityLimit: 30,
  activityKind: ActivityKind.pubQuiz,
  meetingPoint: 'Harbour Room, Bandra West',
).copyWith(name: 'Tuesday Trivia Night');

final _hostReportReviews = [
  for (final (index, (name, rating, comment)) in const [
    (
      'Rhea K.',
      5,
      'Came alone, left with a team for next week. The food round was '
          'brilliant.',
    ),
    (
      'Sameer S.',
      4,
      'Great host and a good crowd. It got loud by round two, but that '
          'was half the fun.',
    ),
    ('Ana D.', 5, 'Best quiz night in Bandra.'),
    ('Kabir R.', 5, 'Will be back.'),
    ('Ishaan S.', 4, 'Fun rounds.'),
    ('Zoya M.', 5, 'Loved the music round.'),
    ('Aanya M.', 5, 'Great host.'),
    ('Dev P.', 5, 'So much fun.'),
    ('Meera N.', 4, 'Good crowd.'),
    ('Arjun T.', 5, 'Brilliant.'),
    ('Tara B.', 5, 'Lovely evening.'),
    ('Nikhil G.', 5, 'Already booked the next one.'),
    ('Sana Q.', 5, 'Perfect Tuesday.'),
    ('Vikram L.', 5, 'Ten out of ten.'),
  ].indexed)
    Review(
      id: 'design-report-review-$index',
      organizerId: hostTodayOrganizer.id,
      eventId: _hostReportEvent.id,
      reviewerName: name,
      rating: rating,
      comment: comment,
      createdAt: _hostReportNow.subtract(Duration(minutes: index)),
    ),
];

List<Object> _hostReportCaptureOverrides() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [hostTodayOrganizer],
    ownedOrganizers: [hostTodayOrganizer],
    analyticsRepository: HostFixtureAnalyticsRepository(
      report: hostInsightsReport(
        topEvents: [
          hostInsightsNight(
            _hostReportEvent.id,
            'Tuesday Trivia Night',
            _hostReportEvent.startTime,
            booked: 24,
            fillRate: 80,
            rating: 4.8,
            revenue: 1297400,
            payments: 24,
            matches: 11,
          ),
        ],
      ),
    ),
  ),
  watchEventParticipationRosterProvider(_hostReportEvent.id).overrideWith(
    (ref) => Stream.value(
      EventParticipationRoster(
        bookedIds: [for (var index = 0; index < 24; index++) 'booked-$index'],
        checkedInIds: [for (var index = 0; index < 26; index++) 'came-$index'],
        waitlistedIds: const [],
      ),
    ),
  ),
  hostEventRosterInsightsProvider(_hostReportEvent.id).overrideWith(
    (ref) => Stream.value(
      HostEventRosterInsights(
        eventId: _hostReportEvent.id,
        organizerId: hostTodayOrganizer.id,
        cutoffAt: _hostReportEvent.startTime,
        sourceCoverage: HostRosterInsightCoverage.exact,
        spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
        rows: [
          for (var index = 0; index < 26; index++)
            HostEventRosterInsight(
              attendeeId: 'design-report-roster-$index',
              contactId: null,
              availability: HostRosterInsightAvailability.ready,
              signals: {
                index < 9
                    ? HostRosterInsightSignal.firstTime
                    : HostRosterInsightSignal.returning,
              },
              priorAttendedEventCount: index < 9 ? 0 : 2,
              priorExpectedEventCount: index < 9 ? 0 : 2,
              priorNoShowCount: 0,
              lastAttendedAt: null,
              attendanceRate: null,
              catchSpend: const [],
            ),
        ],
        computedAt: _hostReportNow,
      ),
    ),
  ),
  watchEventAttendeesProvider(_hostReportEvent.id).overrideWith(
    (ref) => Stream.value([
      for (final (index, name) in const [
        'Rhea Kapoor',
        'Kabir Rao',
        'Ana Dsouza',
      ].indexed)
        EventAttendee(
          id: 'design-report-attendee-$index',
          eventId: _hostReportEvent.id,
          organizerId: hostTodayOrganizer.id,
          displayName: name,
          searchName: name.toLowerCase(),
          source: EventAttendeeSource.catchBooking,
          status: EventAttendeeStatus.registered,
          createdAt: _hostReportNow,
          updatedAt: _hostReportNow,
        ),
    ]),
  ),
  isObviouslyOfflineProvider.overrideWithValue(false),
  hostPhotosReadyControllerProvider.overrideWith2(
    (_) => _HostReportPhotosReadyController(),
  ),
  watchReviewsForEventProvider(
    _hostReportEvent.id,
  ).overrideWith((ref) => Stream.value(_hostReportReviews)),
  watchActiveEventsForOrganizerProvider(
    ActiveOrganizerEventsQuery(
      organizerId: hostTodayOrganizer.id,
      day: _hostReportNow,
    ),
  ).overrideWith((ref) => Stream.value([_hostReportNext])),
  eventHostPhotoAlbumProvider(
    _hostReportEvent.id,
  ).overrideWith((ref) async => _hostReportPhotoAlbum),
];

/// Three shared photos, drawn from the capture fixture portraits.
final _hostReportPhotoAlbum = EventHostPhotoAlbum(
  eventId: _hostReportEvent.id,
  organizerName: hostTodayOrganizer.name,
  access: EventHostPhotoAccess.host,
  maxPhotos: 100,
  open: true,
  guestPhotos: true,
  photos: [
    for (final (index, path) in _eventScenePhotoAssetPaths.take(3).indexed)
      EventHostPhoto(
        photoId: 'capture-host-photo-$index',
        thumbnailUrl: path,
        displayUrl: path,
        width: _eventScenePhotoSizes[index].$1,
        height: _eventScenePhotoSizes[index].$2,
        uploadedByUid: HostOperationsFixtures.hostUid,
        createdAt: _hostReportNow.subtract(Duration(minutes: index)),
        fromGuest: index < 2,
        held: index == 0,
        heldReason: index == 0 ? EventPhotoHeldReason.flagged : null,
      ),
  ],
  urlsExpireAt: _hostReportNow.add(const Duration(minutes: 15)),
);

/// A report whose guests can still be told the photos are ready.
class _HostReportPhotosReadyController extends HostPhotosReadyController {
  @override
  Future<EventPhotosReadyNotice> build(String eventId) async =>
      const EventPhotosReadyNotice(available: true);
}

/// The report's photos while one picked photo uploads and one failed.
class _HostReportUploadingPhotosController extends EventPhotosController {
  @override
  Future<EventPhotosState> build(String eventId) async => EventPhotosState(
    album: _hostReportPhotoAlbum,
    uploads: const [
      EventPhotoUpload(
        photoId: 'capture-upload-1',
        stage: EventPhotoUploadStage.uploading,
        progress: 0.64,
      ),
      EventPhotoUpload(
        photoId: 'capture-upload-2',
        stage: EventPhotoUploadStage.failed,
      ),
    ],
  );
}

Future<void> _driveHostReportToPhotos(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('event-photos')),
    320,
    scrollable: findVerticalScrollable(
      within: find.byKey(const ValueKey('host-event-report-scroll-view')),
    ),
  );
  await pumpFeatureUi(tester);
}

Widget _hostReportCapture() => AppRoleCapture(
  role: AppRole.host,
  child: HostEventReportScreen(
    organizer: hostTodayOrganizer,
    event: _hostReportEvent,
    now: _hostReportNow,
  ),
);

enum _HostOrganizersMutationCaptureMode {
  inlinePending,
  inlineError,
  inlineOffline,
  teamPending,
  teamError,
  teamOffline,
}

class _HostOrganizersMutationCapture extends ConsumerStatefulWidget {
  const _HostOrganizersMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostOrganizersMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostOrganizersMutationCapture> createState() =>
      _HostOrganizersMutationCaptureState();
}

class _HostOrganizersMutationCaptureState
    extends ConsumerState<_HostOrganizersMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // The screen has to follow an action before it can show it.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted || _started) return;
      _started = true;
      _resetMutations();
      _seed();
    });
  }

  void _resetMutations() {
    HostOrganizerEditController.updateOrganizerMutation.reset(ref);
    HostTeamManagementController.addHostMutation.reset(ref);
    HostTeamManagementController.removeHostMutation.reset(ref);
    HostTeamManagementController.transferOwnershipMutation.reset(ref);
  }

  void _seed() {
    switch (widget.mode) {
      case _HostOrganizersMutationCaptureMode.inlinePending:
        _runPending(HostOrganizerEditController.updateOrganizerMutation);
        break;
      case _HostOrganizersMutationCaptureMode.inlineError:
        _runError(
          HostOrganizerEditController.updateOrganizerMutation,
          StateError('Capture club update failed'),
        );
        break;
      case _HostOrganizersMutationCaptureMode.inlineOffline:
        _runError(
          HostOrganizerEditController.updateOrganizerMutation,
          obviousOfflineException(),
        );
        break;
      case _HostOrganizersMutationCaptureMode.teamPending:
        _runPending(HostTeamManagementController.removeHostMutation);
        break;
      case _HostOrganizersMutationCaptureMode.teamError:
        _runError(
          HostTeamManagementController.removeHostMutation,
          StateError('Capture host team update failed'),
        );
        break;
      case _HostOrganizersMutationCaptureMode.teamOffline:
        _runError(
          HostTeamManagementController.removeHostMutation,
          obviousOfflineException(),
        );
        break;
    }
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation, Object error) {
    unawaited(
      mutation
          .run(ref, (_) async => throw error)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _HostCreateOrganizerMutationCaptureMode {
  saveDraftPending,
  saveDraftError,
  submitPending,
  submitError,
  submitOffline,
}

class _HostCreateOrganizerMutationCapture extends ConsumerStatefulWidget {
  const _HostCreateOrganizerMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostCreateOrganizerMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostCreateOrganizerMutationCapture> createState() =>
      _HostCreateOrganizerMutationCaptureState();
}

class _HostCreateOrganizerMutationCaptureState
    extends ConsumerState<_HostCreateOrganizerMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      CreateOrganizerController.submitMutation.reset(ref);
      CreateOrganizerDraftController.saveDraftMutation.reset(ref);
      switch (widget.mode) {
        case _HostCreateOrganizerMutationCaptureMode.saveDraftPending:
          _runPending(CreateOrganizerDraftController.saveDraftMutation);
          break;
        case _HostCreateOrganizerMutationCaptureMode.saveDraftError:
          _runError(
            CreateOrganizerDraftController.saveDraftMutation,
            StateError('Capture club draft save failed'),
          );
          break;
        case _HostCreateOrganizerMutationCaptureMode.submitPending:
          _runPending(CreateOrganizerController.submitMutation);
          break;
        case _HostCreateOrganizerMutationCaptureMode.submitError:
          _runError(
            CreateOrganizerController.submitMutation,
            StateError('Capture club submit failed'),
          );
          break;
        case _HostCreateOrganizerMutationCaptureMode.submitOffline:
          _runError(
            CreateOrganizerController.submitMutation,
            obviousOfflineException(),
          );
          break;
      }
    });
  }

  void _runPending<T>(Mutation<T> mutation) {
    final completer = Completer<T>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError<T>(Mutation<T> mutation, Object error) {
    unawaited(
      mutation
          .run(ref, (_) async => throw error)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

List<Object> _hostCreateEventProviderOverrides({
  Organizer? organizer,
  AsyncValue<Organizer?>? organizerValue,
  List<EventDraft> drafts = const <EventDraft>[],
  String? uid = captureViewerUid,
}) {
  final resolvedOrganizer = organizer ?? _dashboardHostOrganizer;
  return [
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    watchUserProfileProvider.overrideWith((ref) => Stream.value(captureViewer)),
    fetchOrganizerProvider(resolvedOrganizer.id).overrideWithValue(
      organizerValue ?? AsyncData<Organizer?>(resolvedOrganizer),
    ),
    watchOrganizerProvider(resolvedOrganizer.id).overrideWithValue(
      organizerValue ?? AsyncData<Organizer?>(resolvedOrganizer),
    ),
    deviceLocationProvider.overrideWith(CaptureDeviceLocation.new),
    watchOrganizerEventVenuesProvider(
      resolvedOrganizer.id,
    ).overrideWith((ref) => Stream.value(const <OrganizerEventVenue>[])),
    watchOrganizerEventSuccessLayoutsProvider(
      resolvedOrganizer.id,
    ).overrideWith((ref) => Stream.value(const <EventSuccessLayout>[])),
    eventDraftRepositoryProvider.overrideWithValue(
      HostFixtureEventDraftRepository(drafts: drafts),
    ),
    eventRepositoryProvider.overrideWith((ref) => FakeEventRepository()),
  ];
}

List<Object> _hostEditEventProviderOverrides({
  String? uid,
  AsyncValue<Organizer?>? organizerValue,
  AsyncValue<Event?>? eventValue,
  AsyncValue<EventPrivateAccess?>? privateAccessValue,
  Event? event,
}) {
  final effectiveEvent = event ?? _dashboardEditableHostEvent;
  final effectiveUid =
      uid ??
      _dashboardHostOrganizer.ownerOrPrimaryHostUserId ??
      HostOperationsFixtures.hostUid;
  return [
    uidProvider.overrideWithValue(AsyncData<String?>(effectiveUid)),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream.value(
        effectiveUid == HostOperationsFixtures.hostUid
            ? HostOperationsFixtures.owner
            : captureViewer,
      ),
    ),
    fetchOrganizerProvider(_dashboardHostOrganizer.id).overrideWithValue(
      organizerValue ?? AsyncData<Organizer?>(_dashboardHostOrganizer),
    ),
    watchOrganizerProvider(_dashboardHostOrganizer.id).overrideWithValue(
      organizerValue ?? AsyncData<Organizer?>(_dashboardHostOrganizer),
    ),
    watchEventProvider(
      effectiveEvent.id,
    ).overrideWithValue(eventValue ?? AsyncData<Event?>(effectiveEvent)),
    watchEventPrivateAccessProvider(effectiveEvent.id).overrideWithValue(
      privateAccessValue ?? const AsyncData<EventPrivateAccess?>(null),
    ),
    eventWithoutMembershipRules(effectiveEvent.id),
    deviceLocationProvider.overrideWith(CaptureDeviceLocation.new),
    eventRepositoryProvider.overrideWith((ref) => FakeEventRepository()),
  ];
}

enum _HostProfileMutationCaptureMode {
  createPending,
  createError,
  createOffline,
  savePending,
  saveError,
  saveOffline,
  signOutError,
  signOutOffline,
}

/// Opens the switcher the shell opens from the Organizer tab: Today itself
/// names no organizer.
Future<void> _openOrganizerSwitcher(
  WidgetTester tester, {
  required List<Organizer> organizers,
  required String selectedOrganizerId,
}) async {
  unawaited(
    showHostOrganizerSwitcherSheet(
      context: tester.element(find.byType(HostTodayScreen)),
      uid: HostOperationsFixtures.hostUid,
      organizers: organizers,
      selectedOrganizerId: selectedOrganizerId,
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _closeOrganizerSwitcher(WidgetTester tester) async {
  final sheet = find.byType(HostOrganizerSwitcherSheet).evaluate();
  if (sheet.isEmpty) return;
  Navigator.of(sheet.first).pop();
  await pumpFeatureUi(tester);
}

class _HostProfileMutationCapture extends ConsumerStatefulWidget {
  const _HostProfileMutationCapture({required this.mode, required this.child});

  final _HostProfileMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostProfileMutationCapture> createState() =>
      _HostProfileMutationCaptureState();
}

class _HostProfileMutationCaptureState
    extends ConsumerState<_HostProfileMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      _resetMutations();
      _seed();
    });
  }

  void _resetMutations() {
    HostProfileController.ensureProfileMutation.reset(ref);
    HostProfileController.saveProfileMutation.reset(ref);
    AuthSessionController.signOutMutation.reset(ref);
  }

  void _seed() {
    switch (widget.mode) {
      case _HostProfileMutationCaptureMode.createPending:
        _runPending(HostProfileController.ensureProfileMutation);
        break;
      case _HostProfileMutationCaptureMode.createError:
        _runError(
          HostProfileController.ensureProfileMutation,
          StateError('Capture host profile create failed'),
        );
        break;
      case _HostProfileMutationCaptureMode.createOffline:
        _runError(
          HostProfileController.ensureProfileMutation,
          obviousOfflineException(),
        );
        break;
      case _HostProfileMutationCaptureMode.savePending:
        _runPending(HostProfileController.saveProfileMutation);
        break;
      case _HostProfileMutationCaptureMode.saveError:
        _runError(
          HostProfileController.saveProfileMutation,
          StateError('Capture host profile save failed'),
        );
        break;
      case _HostProfileMutationCaptureMode.saveOffline:
        _runError(
          HostProfileController.saveProfileMutation,
          obviousOfflineException(),
        );
        break;
      case _HostProfileMutationCaptureMode.signOutError:
        _runError(
          AuthSessionController.signOutMutation,
          StateError('Capture host sign out failed'),
        );
        break;
      case _HostProfileMutationCaptureMode.signOutOffline:
        _runError(
          AuthSessionController.signOutMutation,
          obviousOfflineException(),
        );
        break;
    }
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation, Object error) {
    unawaited(mutation.run(ref, (_) async => throw error).catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _HostEditEventMutationCaptureMode { submitPending, submitError }

class _HostEditEventMutationCapture extends ConsumerStatefulWidget {
  const _HostEditEventMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostEditEventMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostEditEventMutationCapture> createState() =>
      _HostEditEventMutationCaptureState();
}

class _HostEditEventMutationCaptureState
    extends ConsumerState<_HostEditEventMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      HostEventBookingController.updateHostedEventMutation.reset(ref);
      switch (widget.mode) {
        case _HostEditEventMutationCaptureMode.submitPending:
          _runPending(HostEventBookingController.updateHostedEventMutation);
          break;
        case _HostEditEventMutationCaptureMode.submitError:
          _runError(
            HostEventBookingController.updateHostedEventMutation,
            StateError('Capture host event update failed'),
          );
          break;
      }
    });
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation, Object error) {
    unawaited(mutation.run(ref, (_) async => throw error).catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

List<Object> _hostManageRouteProviderOverrides({
  String? uid,
  Organizer? organizer,
  Event? event,
  AsyncValue<Organizer?>? organizerValue,
  AsyncValue<Event?>? eventValue,
  AsyncValue<EventPrivateAccess?>? privateAccessValue,
  AsyncValue<List<EventInviteLink>>? inviteLinksValue,
  AsyncValue<EventSuccessPlan?>? planValue,
  List<EventSuccessAssignment> assignments = const <EventSuccessAssignment>[],
  List<EventSuccessAssignment> rotationAssignments =
      const <EventSuccessAssignment>[],
  List<EventSuccessPreference> preferences = const <EventSuccessPreference>[],
  List<EventSuccessWingmanRequest> wingmanRequests =
      const <EventSuccessWingmanRequest>[],
  List<PublicProfile> assignmentPeerProfiles = const <PublicProfile>[],
  List<PublicProfile> rotationPeerProfiles = const <PublicProfile>[],
  List<PublicProfile> wingmanProfiles = const <PublicProfile>[],
  List<EventParticipation>? participations,
}) {
  final effectiveOrganizer =
      organizer ?? HostOperationsFixtures.primaryOrganizer;
  final effectiveUid =
      uid ??
      effectiveOrganizer.ownerOrPrimaryHostUserId ??
      HostOperationsFixtures.hostUid;
  final effectiveEvent = event ?? HostOperationsFixtures.privateEvent;
  final effectiveParticipations =
      participations ?? HostOperationsFixtures.participations;
  final roster = EventParticipationRoster.fromParticipations(
    effectiveParticipations,
  );
  final firestore = FakeFirebaseFirestore();
  // Roster labels listen to the view the server writes ahead of time.
  unawaited(
    firestore
        .collection('hostEventRosterInsightViews')
        .doc(effectiveEvent.id)
        .set({
          'schemaVersion': 1,
          'eventId': effectiveEvent.id,
          'organizerId': effectiveOrganizer.id,
          'cutoffAtMillis': effectiveEvent.startTime.millisecondsSinceEpoch,
          'revision': 1,
          'evaluatedAt': Timestamp.fromDate(_captureNow),
          'sourceCoverage': 'exact',
          'incompleteSource': null,
          'rows': const <Object?>[],
        }),
  );
  final functions = _CaptureFirebaseFunctions(const {});
  return [
    uidProvider.overrideWithValue(AsyncData<String?>(effectiveUid)),
    firebaseFirestoreProvider.overrideWithValue(firestore),
    firebaseFunctionsProvider.overrideWithValue(functions),
    appConnectivityProvider.overrideWith(
      (ref) =>
          Stream.value(const <ConnectivityResult>[ConnectivityResult.wifi]),
    ),
    hostAttendanceOutboxStoreProvider.overrideWithValue(
      CaptureHostAttendanceOutboxStore(),
    ),
    fetchOrganizerProvider(effectiveOrganizer.id).overrideWithValue(
      organizerValue ?? AsyncData<Organizer?>(effectiveOrganizer),
    ),
    watchOrganizerProvider(effectiveOrganizer.id).overrideWithValue(
      organizerValue ?? AsyncData<Organizer?>(effectiveOrganizer),
    ),
    watchEventProvider(
      effectiveEvent.id,
    ).overrideWithValue(eventValue ?? AsyncData<Event?>(effectiveEvent)),
    watchEventParticipationRosterProvider(
      effectiveEvent.id,
    ).overrideWith((ref) => Stream.value(roster)),
    watchEventParticipationsForEventProvider(
      effectiveEvent.id,
    ).overrideWith((ref) => Stream.value(effectiveParticipations)),
    watchEventPrivateAccessProvider(effectiveEvent.id).overrideWithValue(
      privateAccessValue ??
          AsyncData<EventPrivateAccess?>(HostOperationsFixtures.privateAccess),
    ),
    watchEventInviteLinksProvider(effectiveEvent.id).overrideWithValue(
      inviteLinksValue ??
          AsyncData<List<EventInviteLink>>(HostOperationsFixtures.inviteLinks),
    ),
    watchEventSuccessPlanProvider(
      effectiveEvent.id,
    ).overrideWithValue(planValue ?? const AsyncData<EventSuccessPlan?>(null)),
    watchEventSuccessAssignmentsProvider(
      effectiveEvent.id,
    ).overrideWith((ref) => Stream.value(assignments)),
    watchEventSuccessRotationAssignmentsProvider(
      effectiveEvent.id,
    ).overrideWith((ref) => Stream.value(rotationAssignments)),
    watchEventSuccessPreferencesProvider(
      effectiveEvent.id,
    ).overrideWith((ref) => Stream.value(preferences)),
    watchEventSuccessWingmanRequestsProvider(
      effectiveEvent.id,
    ).overrideWith((ref) => Stream.value(wingmanRequests)),
    if (assignments.isNotEmpty)
      eventSuccessAssignmentPeerProfilesProvider(
        eventSuccessPeerUidsKey(
          _hostManageAssignmentParticipantUids(assignments),
        ),
      ).overrideWith((ref) async => assignmentPeerProfiles),
    if (rotationAssignments.isNotEmpty)
      eventSuccessAssignmentPeerProfilesProvider(
        eventSuccessPeerUidsKey(
          _hostManageAssignmentParticipantUids(rotationAssignments),
        ),
      ).overrideWith((ref) async => rotationPeerProfiles),
    if (wingmanRequests.isNotEmpty)
      eventSuccessAssignmentPeerProfilesProvider(
        eventSuccessPeerUidsKey(_hostManageWingmanProfileUids(wingmanRequests)),
      ).overrideWith((ref) async => wingmanProfiles),
  ];
}

final class _CaptureFirebaseFunctions extends Fake
    implements FirebaseFunctions {
  _CaptureFirebaseFunctions(this.responses);

  final Map<String, Object?> responses;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _CaptureHttpsCallable(responses[name]);
}

final class _CaptureHttpsCallable extends Fake implements HttpsCallable {
  _CaptureHttpsCallable(this.response);

  final Object? response;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _CaptureHttpsCallableResult<T>(response as T);
}

final class _CaptureHttpsCallableResult<T> extends Fake
    implements HttpsCallableResult<T> {
  _CaptureHttpsCallableResult(this.data);

  @override
  final T data;
}

List<String> _hostManageAssignmentParticipantUids(
  List<EventSuccessAssignment> assignments,
) {
  final uids = <String>{
    for (final assignment in assignments) ...[
      assignment.uid,
      ...assignment.allPeerUids,
    ],
  }.toList()..sort();
  return uids;
}

List<String> _hostManageWingmanProfileUids(
  List<EventSuccessWingmanRequest> requests,
) {
  final uids = <String>{
    for (final request in requests) ...[
      request.requesterUid,
      request.targetUid,
    ],
  }.toList()..sort();
  return uids;
}

/// The event route on its live section, which reads the event itself: the
/// route-owned loading, error, not-found and access states.
Widget _hostManageRouteCapture({
  Organizer? organizer,
  Event? event,
  bool includeInitialEvent = true,
  HostEventManageSection initialSection = HostEventManageSection.live,
}) {
  final effectiveOrganizer =
      organizer ?? HostOperationsFixtures.primaryOrganizer;
  final effectiveEvent = event ?? HostOperationsFixtures.privateEvent;
  final referenceNow = switch (initialSection) {
    HostEventManageSection.setup || HostEventManageSection.guests =>
      effectiveEvent.startTime.subtract(const Duration(hours: 1)),
    HostEventManageSection.live => effectiveEvent.startTime,
    HostEventManageSection.report => effectiveEvent.endTime.add(
      const Duration(minutes: 1),
    ),
  };
  return AppRoleCapture(
    role: AppRole.host,
    child: HostEventManageRouteScreen(
      organizerId: effectiveOrganizer.id,
      eventId: effectiveEvent.id,
      initialEvent: includeInitialEvent ? effectiveEvent : null,
      initialSection: initialSection,
      referenceNow: referenceNow,
    ),
  );
}

Future<void> _verifyScheduleLockedCapture(WidgetTester tester) async {
  expect(
    find.text('The date and time are fixed', skipOffstage: false),
    findsOneWidget,
  );
  expect(
    find.byKey(const ValueKey('create-locked-schedule'), skipOffstage: false),
    findsOneWidget,
  );
}

/// Changes the event and reviews it, so the edit shows what it still needs.
Future<void> _driveEditValidationCapture(WidgetTester tester) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey('create-name')),
      matching: find.byType(TextField),
    ),
    'Seafront miles',
  );
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('edit-event-review')));
  await tester.pump();
}

enum _HostManageInviteLinkMutationCaptureMode { pending, error }

class _HostManageInviteLinkMutationCapture extends ConsumerStatefulWidget {
  const _HostManageInviteLinkMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostManageInviteLinkMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostManageInviteLinkMutationCapture> createState() =>
      _HostManageInviteLinkMutationCaptureState();
}

class _HostManageInviteLinkMutationCaptureState
    extends ConsumerState<_HostManageInviteLinkMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>(() {
        if (mounted) _start();
      }),
    );
  }

  void _start() {
    if (_started) return;
    _started = true;
    _resetMutations();
    switch (widget.mode) {
      case _HostManageInviteLinkMutationCaptureMode.pending:
        _runPending(HostEventManageController.createInviteLinkMutation);
        break;
      case _HostManageInviteLinkMutationCaptureMode.error:
        _runError(
          HostEventManageController.disableInviteLinkMutation,
          StateError('Capture Host Manage invite link mutation failed'),
        );
        break;
    }
  }

  void _resetMutations() {
    HostEventManageController.createInviteLinkMutation.reset(ref);
    HostEventManageController.copyInviteLinkMutation.reset(ref);
    HostEventManageController.disableInviteLinkMutation.reset(ref);
    HostEventManageController.sharePrivateLinkMutation.reset(ref);
  }

  void _runPending<T>(Mutation<T> mutation) {
    final completer = Completer<T>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError<T>(Mutation<T> mutation, Object error) {
    unawaited(
      mutation
          .run(ref, (_) async => throw error)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _HostManagePrivateLinkShareMutationCaptureMode { pending, error }

class _HostManagePrivateLinkShareMutationCapture
    extends ConsumerStatefulWidget {
  const _HostManagePrivateLinkShareMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostManagePrivateLinkShareMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostManagePrivateLinkShareMutationCapture> createState() =>
      _HostManagePrivateLinkShareMutationCaptureState();
}

class _HostManagePrivateLinkShareMutationCaptureState
    extends ConsumerState<_HostManagePrivateLinkShareMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>(() {
        if (mounted) _start();
      }),
    );
  }

  void _start() {
    if (_started) return;
    _started = true;
    HostEventManageController.sharePrivateLinkMutation.reset(ref);
    switch (widget.mode) {
      case _HostManagePrivateLinkShareMutationCaptureMode.pending:
        _runPending(HostEventManageController.sharePrivateLinkMutation);
        break;
      case _HostManagePrivateLinkShareMutationCaptureMode.error:
        _runError(
          HostEventManageController.sharePrivateLinkMutation,
          StateError('Capture Host Manage private link share failed'),
        );
        break;
    }
  }

  void _runPending<T>(Mutation<T> mutation) {
    final completer = Completer<T>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError<T>(Mutation<T> mutation, Object error) {
    unawaited(
      mutation
          .run(ref, (_) async => throw error)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _HostManageReportExportMutationCaptureMode { pending, error }

class _HostManageReportExportMutationCapture extends ConsumerStatefulWidget {
  const _HostManageReportExportMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostManageReportExportMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostManageReportExportMutationCapture> createState() =>
      _HostManageReportExportMutationCaptureState();
}

class _HostManageReportExportMutationCaptureState
    extends ConsumerState<_HostManageReportExportMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>(() {
        if (mounted) _start();
      }),
    );
  }

  void _start() {
    if (_started) return;
    _started = true;
    HostEventManageController.shareOpsReportMutation.reset(ref);
    HostEventManageController.shareRevenueReportMutation.reset(ref);
    switch (widget.mode) {
      case _HostManageReportExportMutationCaptureMode.pending:
        _runPending(HostEventManageController.shareRevenueReportMutation);
        break;
      case _HostManageReportExportMutationCaptureMode.error:
        _runError(
          HostEventManageController.shareOpsReportMutation,
          StateError('Capture Host Manage report export failed'),
        );
        break;
    }
  }

  void _runPending<T>(Mutation<T> mutation) {
    final completer = Completer<T>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError<T>(Mutation<T> mutation, Object error) {
    unawaited(
      mutation
          .run(ref, (_) async => throw error)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _HostManageActionMutationCaptureMode {
  cancelPending,
  cancelError,
  deletePending,
  deleteError,
}

class _HostManageActionMutationCapture extends ConsumerStatefulWidget {
  const _HostManageActionMutationCapture({
    required this.mode,
    required this.child,
  });

  final _HostManageActionMutationCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_HostManageActionMutationCapture> createState() =>
      _HostManageActionMutationCaptureState();
}

class _HostManageActionMutationCaptureState
    extends ConsumerState<_HostManageActionMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>(() {
        if (mounted) _start();
      }),
    );
  }

  void _start() {
    if (_started) return;
    _started = true;
    _resetMutations();
    switch (widget.mode) {
      case _HostManageActionMutationCaptureMode.cancelPending:
        _runPending(HostEventBookingController.hostCancelEventMutation);
        break;
      case _HostManageActionMutationCaptureMode.cancelError:
        _runError(
          HostEventBookingController.hostCancelEventMutation,
          StateError('Capture Host Manage cancel event failed'),
        );
        break;
      case _HostManageActionMutationCaptureMode.deletePending:
        _runPending(HostEventBookingController.deleteEventMutation);
        break;
      case _HostManageActionMutationCaptureMode.deleteError:
        _runError(
          HostEventBookingController.deleteEventMutation,
          StateError('Capture Host Manage delete event failed'),
        );
        break;
    }
  }

  void _resetMutations() {
    HostEventBookingController.hostCancelEventMutation.reset(ref);
    HostEventBookingController.deleteEventMutation.reset(ref);
  }

  void _runPending<T>(Mutation<T> mutation) {
    final completer = Completer<T>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError<T>(Mutation<T> mutation, Object error) {
    unawaited(
      mutation
          .run(ref, (_) async => throw error)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// Expanded deterministic data for the explicitly requested before/after preview.
// The canonical capture remains unchanged unless AUDIENCE_VALUES_FIXTURE is set.
class _CaptureHostFormEditorController extends HostFormEditorController {
  @override
  bool editorBoundTo(String? accountId) => true;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) async =>
      HostFormEditorState(
        editor: HostFormEditor(
          form: _hostFormBuilderAuditSummary(organizerId, formId),
          definition: HostFormDefinition.fromMap(
            _hostFormBuilderAuditDefinition(),
          ),
          validationIssues: const [],
        ),
        canUndo: true,
      );
}

HostFormSummary _hostFormBuilderAuditSummary(
  String organizerId,
  String formId,
) => HostFormSummary(
  organizerId: organizerId,
  formId: formId,
  title: 'Saturday Social application',
  description: 'A concise application for the next Saturday Social.',
  purpose: HostFormPurpose.application,
  status: HostFormLifecycleStatus.draft,
  templateId: 'event_application',
  publicFormId: 'public-$formId',
  defaultTargetKind: HostFormTargetKind.organizer,
  defaultTargetId: organizerId,
  activeVersionId: null,
  draftRevision: 4,
  publishedVersion: 0,
  submittedResponseCount: 0,
  consequences: const HostFormConsequences(
    coverage: HostFormConsequenceCoverage.exact,
    identityPolicy: HostFormIdentityPolicy.emailOrPhoneVerified,
    enabledAutomationActionKinds: {
      HostFormAutomationActionKind.createCrmContact,
    },
  ),
  updatedAt: DateTime(2026, 8, 31, 8, 45),
  publishedAt: null,
  lastResponseAt: null,
);

Map<String, Object?> _hostFormBuilderAuditDefinition() => {
  'schemaVersion': 1,
  'title': 'Saturday Social application',
  'description': 'A concise application for the next Saturday Social.',
  'purpose': 'application',
  'defaultTargetKind': 'organizer',
  'identityPolicy': 'emailOrPhoneVerified',
  'sections': [
    {
      'sectionId': 'about_you',
      'title': 'About you',
      'description': 'The essentials we need to review your application.',
      'pageBreak': false,
      'questions': [
        _hostFormBuilderAuditQuestion(
          id: 'full_name',
          label: 'Full name',
          kind: 'shortText',
          canonicalFieldId: 'fullName',
        ),
        _hostFormBuilderAuditQuestion(
          id: 'phone_number',
          label: 'Phone number',
          kind: 'phone',
          canonicalFieldId: 'phoneNumber',
        ),
      ],
    },
    {
      'sectionId': 'intent',
      'title': 'What brings you here?',
      'description': null,
      'pageBreak': false,
      'questions': [
        _hostFormBuilderAuditQuestion(
          id: 'looking_for',
          label: 'What are you hoping to find?',
          kind: 'longText',
          required: false,
        ),
      ],
    },
  ],
  'logicRules': <Object?>[],
  'appearance': {
    'preset': 'editorial',
    'logoAssetId': null,
    'coverAssetId': null,
    'activityKind': null,
  },
  'availability': {
    'opensAt': null,
    'closesAt': null,
    'responseLimit': null,
    'closedMessage': null,
  },
  'consent': {
    'consentCopy':
        'I consent to this information being used for this application.',
    'consentVersion': 'v1',
    'retentionCopy':
        'Responses are retained for the application review period.',
  },
  'completion': {
    'title': 'Application received',
    'message': 'We will be in touch after the review.',
    'actionKind': 'none',
    'actionLabel': null,
    'actionUrl': null,
  },
};

Map<String, Object?> _hostFormBuilderAuditQuestion({
  required String id,
  required String label,
  required String kind,
  String? canonicalFieldId,
  bool required = true,
}) => {
  'questionId': id,
  'key': id,
  'label': label,
  'helpText': null,
  'kind': kind,
  'required': required,
  'options': <Object?>[],
  'canonicalFieldId': canonicalFieldId,
  'privacyClass': canonicalFieldId == null ? 'organizerCustom' : 'contact',
  'prefillPolicy': 'never',
  'hostPresentation': 'detailOnly',
  'validation': {
    'minLength': null,
    'maxLength': null,
    'minNumber': null,
    'maxNumber': null,
    'earliestDate': null,
    'latestDate': null,
    'minSelections': null,
    'maxSelections': null,
    'maxFileCount': null,
    'maxFileSizeBytes': null,
    'allowedMimeTypes': <Object?>[],
    'patternPreset': null,
    'customError': null,
  },
};

NetworkException _matchesOfflineException({required String action}) {
  return MatchesChatSurfaceFixtures.offlineException(action: action);
}

final _hostEvent = captureFixtures.hostDemoEvent(
  role: 'hostLiveConsole',
  organizer: _dashboardHostOrganizer,
);

final _hostHomeLongNameOwnerOrganizer = HostOperationsFixtures.primaryOrganizer
    .copyWith(
      id: 'host-home-long-owner-club',
      name: 'Bandra Sea Face Morning Run Club for New Members',
      area: 'Bandra West Promenade',
    );

final _hostHomeLongNameCoHostedOrganizer = HostOperationsFixtures
    .coHostedOrganizer
    .copyWith(
      id: 'host-home-long-cohost-club',
      name: 'South Mumbai Rooftop Dinner Collective With Guest Hosts',
      area: 'Fort and Kala Ghoda',
    );

final _hostHomeLongNameEvent = HostOperationsFixtures.upcomingEvent.copyWith(
  id: 'host-home-long-name-event',
  organizerId: _hostHomeLongNameOwnerOrganizer.id,
  meetingPoint: 'Bandra West Promenade amphitheatre',
  meetingLocation: HostOperationsFixtures.upcomingEvent.meetingLocation!
      .copyWith(name: 'Bandra West Promenade amphitheatre'),
);

const _authHostBrandImages = <ImageProvider<Object>>[
  AssetImage(SplashScreen.hostLightIconAsset),
  AssetImage(SplashScreen.hostDarkIconAsset),
  AssetImage('flags/in.png', package: 'country_code_picker'),
  AssetImage('flags/au.png', package: 'country_code_picker'),
];

EventRehearsalBootstrap _eventRehearsalRuntimeCaptureBootstrap() {
  const names = <String>[
    'Jordan Ellis',
    'Sofia Martinez',
    'Ethan Brooks',
    'Aisha Williams',
    'Daniel Kim',
    'Priya Nair',
    'Noah Wilson',
    'Zara Khan',
    'Lucas Chen',
    'Emma Davis',
    'Arjun Mehta',
    'Olivia Moore',
    'Liam Brown',
    'Ananya Rao',
    'Mateo Garcia',
    'Isla Taylor',
    'Kabir Singh',
    'Ava Johnson',
    'Leo Martin',
    'Mia Thompson',
    'Maya Shah',
    'Aarav Patel',
    'Nina Clark',
    'Sam Rivera',
  ];
  final virtualNow = DateTime(2026, 8, 21, 19, 42);
  return EventRehearsalBootstrap(
    session: EventRehearsalSession(
      id: 'capture-rehearsal',
      organizerId: 'capture-club',
      sourceEventId: 'capture-source-event',
      scenario: EventRehearsalScenario.lateAndNoShow,
      seed: 42,
      actorCount: names.length,
      actionCount: 3,
      status: EventRehearsalStatus.running,
      setup: const EventRehearsalSetup(
        title: 'Sunday Morning Singles Mixer',
        locationName: 'Courtyard Room',
        durationMinutes: 120,
        hostGoal: 'Learn the real Host runtime before event day',
        attendeePrompt: 'Meet someone new at your table',
        modules: [
          EventRehearsalModule.arrival,
          EventRehearsalModule.firstHello,
          EventRehearsalModule.pods,
          EventRehearsalModule.rotations,
          EventRehearsalModule.conversationCues,
          EventRehearsalModule.reveal,
        ],
      ),
      setupRevision: 2,
      runtimeRevision: 4,
      activeStepIndex: 1,
      virtualNow: virtualNow,
      fault: EventRehearsalFault.none,
      expiresAt: virtualNow.add(const Duration(hours: 20)),
    ),
    actors: [
      for (final indexed in names.indexed)
        EventRehearsalActor(
          actorId: 'capture-actor-${indexed.$1 + 1}',
          displayName: indexed.$2,
          persona: indexed.$1 == 20 ? 'placementPractice' : 'socialRegular',
          status: switch (indexed.$1) {
            <= 20 => EventRehearsalActorStatus.present,
            21 || 22 => EventRehearsalActorStatus.expected,
            _ => EventRehearsalActorStatus.noShow,
          },
          guestMoment: EventRehearsalGuestMoment.assignment,
          optedOut: false,
          keepApartActorIds: const [],
          helpRequested: false,
          promptCompleted: indexed.$1 < 16,
          layoutUnitId: switch (indexed.$1) {
            12 => 'table-6',
            15 => 'table-5',
            19 => 'table-6',
            20 => 'table-1',
            < 23 => 'table-${(indexed.$1 ~/ 4) + 1}',
            _ => null,
          },
          confirmedLayoutUnitId: indexed.$1 < 20
              ? switch (indexed.$1) {
                  12 => 'table-6',
                  15 => 'table-5',
                  19 => 'table-6',
                  _ => 'table-${(indexed.$1 ~/ 4) + 1}',
                }
              : null,
        ),
    ],
    actions: [
      EventRehearsalActionRecord(
        clientActionId: 'capture-action-1',
        actorId: 'capture-actor-21',
        kind: 'behavior',
        name: 'placementAssigned',
        runtimeRevision: 4,
        virtualNow: virtualNow,
      ),
    ],
    guestUrl: '${Brand.webOrigin}/rehearse/capture-companion',
    canUseInternalFaults: true,
  );
}

// The seated night behind `host_live_room_workspace`: a saved room layout,
// its assignments and roster, opened on the rebuilt live console.
final _hostLiveReferenceOperationalAttendees = List<EventAttendee>.generate(
  24,
  (index) => EventAttendee(
    id: 'host-live-attendee-$index',
    eventId: _hostLiveReferenceEvent.id,
    organizerId: _hostLiveReferenceEvent.organizerId,
    displayName: 'Guest ${index + 1}',
    searchName: 'guest ${index + 1}',
    source: EventAttendeeSource.hostImport,
    status: index < 18
        ? EventAttendeeStatus.checkedIn
        : EventAttendeeStatus.registered,
    createdAt: DateTime(2026, 6, 9, 18),
    updatedAt: DateTime(2026, 6, 9, 19),
    checkedInAt: index < 18 ? DateTime(2026, 6, 9, 19) : null,
  ),
);

final _hostLiveReferenceOrganizer = _dashboardHostOrganizer.copyWith(
  name: 'Harbour Line Social',
);

final _hostLiveReferenceParticipationRepository =
    FakeEventParticipationRepository()
      ..eventParticipations[_hostLiveReferenceEvent.id] = const [];

final _hostLiveReferencePublicProfileRepository = FakePublicProfileRepository()
  ..profiles = _hostLiveReferenceProfiles;

final _hostLiveRoomAssignments = <EventSuccessAssignment>[
  for (final indexed in _hostLiveReferenceProfiles.take(20).indexed)
    EventSuccessAssignment(
      id: '${_hostLiveRoomReferenceEvent.id}_micro_pods_${indexed.$2.uid}',
      eventId: _hostLiveRoomReferenceEvent.id,
      organizerId: _hostLiveRoomReferenceEvent.organizerId,
      uid: indexed.$2.uid,
      moduleId: EventSuccessModuleCatalog.microPods.id,
      label:
          'Table ${(_hostLiveRoomAssignmentUnitIds[indexed.$1].split('-').last)}',
      displayTitle: indexed.$2.name,
      displaySubtitle: indexed.$1 == 0 ? 'Late arrival' : null,
      peerUids: indexed.$1 == 0
          ? const []
          : [
              _hostLiveReferenceProfiles[indexed.$1 == 19 ? 1 : indexed.$1 + 1]
                  .uid,
            ],
      unitKind: 'pods',
      unitIndex: indexed.$1,
      unitLabel:
          'Table ${_hostLiveRoomAssignmentUnitIds[indexed.$1].split('-').last}',
      layoutUnitId: _hostLiveRoomAssignmentUnitIds[indexed.$1],
      confirmedLayoutUnitId:
          _hostLiveRoomUnconfirmedIndexes.contains(indexed.$1)
          ? null
          : _hostLiveRoomAssignmentUnitIds[indexed.$1],
      source: 'capture_room_runtime_v1',
      createdAt: _hostLiveRoomReferenceEvent.startTime,
      updatedAt: _hostLiveRoomReferenceEvent.startTime,
    ),
];

final _hostLiveRoomReferenceEvent = _hostLiveReferenceEvent.copyWith(
  eventFormat: EventFormatSnapshot.custom(
    label: 'Singles table mixer',
    interactionModel: EventInteractionModel.pairedRotations,
  ),
);

final _hostLiveRoomReferenceLayout = EventSuccessLayout(
  layoutId: 'host-live-room-six-rounds',
  label: 'Six round tables',
  units: [
    for (var index = 0; index < 6; index += 1)
      EventSuccessLayoutUnit(
        id: 'round-${index + 1}',
        label: 'Table ${index + 1}',
        shape: EventSuccessLayoutShape.round,
        capacity: 4,
        gridX: index % 2,
        gridY: index ~/ 2,
        order: index + 1,
      ),
  ],
);

final _hostLiveRoomReferencePlan =
    EventSuccessPlan.defaultForEvent(
      _hostLiveRoomReferenceEvent,
      now: _captureNow,
    ).copyWith(
      activeStepIndex: 1,
      status: EventSuccessPlanStatus.live,
      frozenAt: _captureNow,
      layoutId: _hostLiveRoomReferenceLayout.layoutId,
    );

final _hostLiveRoomRoster = EventParticipationRoster(
  bookedIds: [for (final profile in _hostLiveReferenceProfiles) profile.uid],
  checkedInIds: [
    for (final profile in _hostLiveReferenceProfiles.take(20)) profile.uid,
  ],
  waitlistedIds: const [],
  checkedInAtByUid: {
    for (final profile in _hostLiveReferenceProfiles.take(20))
      profile.uid: _hostLiveRoomReferenceEvent.startTime,
  },
);

final _hostLiveReferenceEvent = _hostEvent.copyWith(
  startTime: DateTime(2026, 6, 9, 20),
  endTime: DateTime(2026, 6, 9, 22),
  meetingPoint: 'The Salt Air Bar',
  meetingLocation: const EventMeetingLocation(
    name: 'The Salt Air Bar',
    address: 'Bandra West, Mumbai',
    latitude: 19.0607,
    longitude: 72.8362,
  ),
  startingPointLat: 19.0607,
  startingPointLng: 72.8362,
  locationDetails: 'The Salt Air Bar',
  eventFormat: const EventFormatSnapshot(
    activityKind: ActivityKind.pubQuiz,
    interactionModel: EventInteractionModel.hostLedProgram,
    customActivityLabel: 'trivia night',
    defaultPlaybookId: 'host_led_social',
  ),
  distanceKm: 0,
  bookedCount: 24,
  checkedInCount: 18,
  waitlistedCount: 0,
  capacityLimit: 30,
);

final _hostLiveReferenceProfiles = captureFixtures.rosterProfiles(count: 24);

const _hostLiveRoomAssignmentUnitIds = <String>[
  'round-1',
  'round-1',
  'round-1',
  'round-1',
  'round-2',
  'round-2',
  'round-2',
  'round-2',
  'round-3',
  'round-3',
  'round-3',
  'round-3',
  'round-4',
  'round-4',
  'round-4',
  'round-5',
  'round-5',
  'round-5',
  'round-6',
  'round-6',
];

const _hostLiveRoomUnconfirmedIndexes = <int>{0, 8, 15};

/// Marketing captures by catalog id. Each is built only when requested, so a
/// marketing render never evaluates another capture's fixtures.
final marketingScreenCaptures = <String, ScreenCaptureEntry Function()>{
  'host_live_phone_colleges': () => hostLivePhoneCollegesCapture,
  'host_live_phone_communities': () => hostLivePhoneCommunitiesCapture,
  'host_live_phone_creators': () => hostLivePhoneCreatorsCapture,
  'host_live_phone_facilities': () => hostLivePhoneFacilitiesCapture,
  'host_live_phone_outdoors': () => hostLivePhoneOutdoorsCapture,
  'host_live_phone_racket_sports': () => hostLivePhoneRacketSportsCapture,
  'host_live_phone_runs': () => hostLivePhoneRunsCapture,
  'host_live_phone_studios': () => hostLivePhoneStudiosCapture,
  'host_live_phone_suppers': () => hostLivePhoneSuppersCapture,
  'host_live_phone_teams': () => hostLivePhoneTeamsCapture,
  'host_live_phone_workshops': () => hostLivePhoneWorkshopsCapture,
  'host_live_phone_quiz': () => hostLivePhoneQuizCapture,
  'host_seating_supper': () => hostSeatingSupperCapture,
  'host_groups_back_trek': () => hostGroupsBackTrekCapture,
  'host_groups_back_run': () => hostGroupsBackRunCapture,
  'host_crawl_sweep': () => hostCrawlSweepCapture,
  'host_mix_teams': () => hostMixTeamsCapture,
  'host_rules_supper': () => hostRulesSupperCapture,
  'host_rules_quiz': () => hostRulesQuizCapture,
  'host_rules_teams': () => hostRulesTeamsCapture,
  'host_door_workshop': () => hostDoorWorkshopCapture,
  'host_door_run': () => hostDoorRunCapture,
  'host_door_supper': () => hostDoorSupperCapture,
  'host_door_crawl': () => hostDoorCrawlCapture,
  'host_response_workshop': () => hostResponseWorkshopCapture,
  'host_response_trek': () => hostResponseTrekCapture,
  'host_response_committee': () => hostResponseCommitteeCapture,
  'host_responses_committee': () => hostResponsesCommitteeCapture,
  'host_create_outdoors': () => hostCreateOutdoorsCapture,
  'host_create_workshops': () => hostCreateWorkshopsCapture,
  'host_create_creators': () => hostCreateCreatorsCapture,
  'host_create_brands': () => hostCreateBrandsCapture,
  'host_offsite_arrivals': () => hostOffsiteArrivalsCapture,
  'host_offsite_hotel_desk': () => hostOffsiteHotelDeskCapture,
  'host_events_community': () => hostEventsCommunityCapture,
  'host_report_run': () => hostReportRunCapture,
  'host_report_courts': () => hostReportCourtsCapture,
  'host_report_supper': () => hostReportSupperCapture,
  'host_programme_guests_desktop': () => hostProgramGuestsDesktopCapture,
  'host_programme_rooms_desktop': () => hostProgramRoomsDesktopCapture,
  'host_programme_message_phone': () => hostProgramMessagePhoneCapture,
  'host_programme_live_board_desktop': () => hostProgramLiveBoardDesktopCapture,
  'host_programme_reconcile_desktop': () => hostProgramReconcileDesktopCapture,
  'host_programme_inbox_phone': () => hostProgramInboxPhoneCapture,
  'host_staff_door_phone': () => hostStaffDoorPhoneCapture,
  'host_staff_departures_phone': () => hostStaffDeparturesPhoneCapture,
  'host_home_dashboard': () => hostHomeDashboardCapture,
  'host_today_needs_you_fragment': () => hostTodayNeedsYouFragmentCapture,
  'host_door_arriving': () => hostDoorArrivingCapture,
  'host_door_arriving_new_guest_fragment': () =>
      hostDoorArrivingNewGuestFragmentCapture,
  'host_door_arriving_regular_fragment': () =>
      hostDoorArrivingRegularFragmentCapture,
  'host_door_in': () => hostDoorInCapture,
  'host_live_now_tablet': () => hostLiveNowTabletCapture,
  'host_live_needs_phone': () => hostLiveNeedsPhoneCapture,
  'host_live_scores_phone': () => hostLiveScoresPhoneCapture,
  'host_live_scores_team_fragment': () => hostLiveScoresTeamFragmentCapture,
  'host_live_scores_standings_fragment': () =>
      hostLiveScoresStandingsFragmentCapture,
  'host_live_scores_third_team_fragment': () =>
      hostLiveScoresThirdTeamFragmentCapture,
  'host_formats_courts_setup_phone': () => hostFormatsCourtsSetupPhoneCapture,
  'host_formats_courts_phone': () => hostFormatsCourtsPhoneCapture,
  'host_formats_courts_court_fragment': () =>
      hostFormatsCourtsCourtFragmentCapture,
  'host_formats_courts_sitting_out_fragment': () =>
      hostFormatsCourtsSittingOutFragmentCapture,
  'host_formats_mix_phone': () => hostFormatsMixPhoneCapture,
  'host_formats_crawl_phone': () => hostFormatsCrawlPhoneCapture,
  'host_formats_crawl_move_phone': () => hostFormatsCrawlMovePhoneCapture,
  'host_formats_crawl_move_message_fragment': () =>
      hostFormatsCrawlMoveMessageFragmentCapture,
  'host_formats_crawl_move_map_fragment': () =>
      hostFormatsCrawlMoveMapFragmentCapture,
  'host_formats_pods_phone': () => hostFormatsPodsPhoneCapture,
  'host_formats_pods_chatty_fragment': () =>
      hostFormatsPodsChattyFragmentCapture,
  'host_formats_pods_needs_pod_fragment': () =>
      hostFormatsPodsNeedsPodFragmentCapture,
  'host_formats_rules_phone': () => hostFormatsRulesPhoneCapture,
  'host_formats_rules_consent_fragment': () =>
      hostFormatsRulesConsentFragmentCapture,
  'host_formats_rules_first_time_fragment': () =>
      hostFormatsRulesFirstTimeFragmentCapture,
  'host_live_console': () => hostLiveConsoleCapture,
  'host_post_event_report': () => hostPostEventReportCapture,
  'host_create_colleges': () => hostCreateCollegesCapture,
  'host_create_communities': () => hostCreateCommunitiesCapture,
  'host_create_nightlife': () => hostCreateNightlifeCapture,
  'host_create_racket_sports': () => hostCreateRacketSportsCapture,
  'host_create_runs': () => hostCreateRunsCapture,
  'host_create_studios': () => hostCreateStudiosCapture,
  'host_create_suppers': () => hostCreateSuppersCapture,
  'host_create_teams': () => hostCreateTeamsCapture,
  'host_create_venues': () => hostCreateVenuesCapture,
  'host_post_event_report_more': () => hostPostEventReportMoreCapture,
  'host_insights_phone': () => hostInsightsPhoneCapture,
  'host_application_detail': () => hostApplicationDetailCapture,
  'host_application_supper': () => hostApplicationSupperCapture,
  'host_organizer_memberships': () => hostOrganizerMembershipsCapture,
  'host_event_share_links': () => hostEventShareLinksCapture,
  'host_event_share_links_whatsapp_fragment': () =>
      hostEventShareLinksWhatsappFragmentCapture,
  'host_organizer_payments_phone': () => hostOrganizerPaymentsPhoneCapture,
  'host_organizer_team_phone': () => hostOrganizerTeamPhoneCapture,
  'host_staff_arrivals_phone': () => hostStaffArrivalsPhoneCapture,
  'host_automations_phone': () => hostAutomationsPhoneCapture,
  'host_person_phone': () => hostPersonPhoneCapture,
  'host_people_phone': () => hostPeoplePhoneCapture,
  'host_people_regular_fragment': () => hostPeopleRegularFragmentCapture,
  'host_people_drifting_fragment': () => hostPeopleDriftingFragmentCapture,
  'host_response_phone': () => hostResponsePhoneCapture,
  'host_responses_phone': () => hostResponsesPhoneCapture,
  'host_form_responses_new_fragment': () => hostFormResponsesNewFragmentCapture,
  'host_advocates_phone': () => hostAdvocatesPhoneCapture,
  'host_campaign_phone': () => hostCampaignPhoneCapture,
  'host_door_offline_phone': () => hostDoorOfflinePhoneCapture,
  'host_door_staff_phone': () => hostDoorStaffPhoneCapture,
  'host_duplicates_phone': () => hostDuplicatesPhoneCapture,
  'host_personal_message_phone': () => hostPersonalMessagePhoneCapture,
  'host_rehearsal_phone': () => hostRehearsalPhoneCapture,
  'host_reviews_phone': () => hostReviewsPhoneCapture,
  'host_waitlist_phone': () => hostWaitlistPhoneCapture,
  'host_create_first_event': () => hostCreateFirstEventCapture,
};

final screenCaptureCatalog = <ScreenCaptureEntry>[
  ...hostApplicationSortCaptures,
  ...hostSheetCaptures,
  ...hostEventRequestCaptures,
  ...hostEventEditChangeCaptures,
  ...hostSeriesDatesCaptures,
  ...hostChatPageCaptures,
  ...hostEventPageCaptures,
  hostCampaignFormCapture,
  ...hostConversationCaptures,
  hostDoorPaymentQrCapture,
  hostFormatsCrawlChangePhoneCapture,
  ...hostOrganizerAgentCaptures,
  ...hostOrganizerTeamAccessCaptures,
  ...hostOrganizerTabStateCaptures,
  ...hostOrganizerPageCaptures,
  ...hostOnboardingStateCaptures,
  ...matchesCaptures,
  ...hostPeopleOfferPageCaptures,
  ...hostStatePageCaptures,
  ...hostWorkPageCaptures,
  ...hostProgramSheetCaptures,
  ...hostLodgingPageCaptures,
  ...hostStaffPageCaptures,
  ...hostAssistanceSheetCaptures,
  ...hostAssistanceSetupCaptures,
  ...hostGuestListSheetCaptures,
  ...hostRehearsalSheetCaptures,
  ScreenCaptureEntry(
    id: 'host_programme_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerProgramCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_function_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerFunctionCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_phone',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerGuestsCapture(),
  ),
  hostProgramGuestsDesktopCapture,
  ScreenCaptureEntry(
    id: 'host_programme_household_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerHouseholdCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerTravelCapture(),
  ),
  hostProgramRoomsDesktopCapture,
  ScreenCaptureEntry(
    id: 'host_programme_trips_desktop',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerTripsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_create_phone',
    routeIds: const <String>['hostCreateProgramScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerCreateCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_messages_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerMessagesCapture(),
  ),
  hostProgramMessagePhoneCapture,
  ScreenCaptureEntry(
    id: 'host_programme_live_board_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerLiveBoardCapture(),
  ),
  hostProgramLiveBoardDesktopCapture,
  ScreenCaptureEntry(
    id: 'host_programme_branding_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerBrandingCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_id_tracker_desktop',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerIdTrackerCapture(),
  ),
  hostProgramReconcileDesktopCapture,
  ScreenCaptureEntry(
    id: 'host_programme_photos_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerPhotosCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_desktop',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerInboxCapture(),
  ),
  hostProgramInboxPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_programme_assistant_phone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerAssistantCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programmes_home_phone',
    routeIds: const <String>['hostProgramsScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerHomeCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programmes_home_desktop',
    routeIds: const <String>['hostProgramsScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: plannerCaptureOverrides(),
    builder: (context) => plannerHomeCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_work_phone',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_jobs_phone',
    routeIds: const <String>['hostWorkProgramScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffJobsCapture(),
  ),
  hostStaffArrivalsPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_staff_dispatch_phone',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffDispatchCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_dispatch_sheet_phone',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffDispatchCapture(sheet: true),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_hotel_desk_phone',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  hostStaffDoorPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_staff_lead_phone',
    routeIds: const <String>['hostWorkNowScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffLeadCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_alerts_phone',
    routeIds: const <String>['hostWorkAttentionScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (context) => hostStaffAlertsCapture(),
  ),
  hostStaffDeparturesPhoneCapture,
  hostPeoplePhoneCapture,
  ScreenCaptureEntry(
    id: 'host_people_desktop',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostPeopleDesktopCapture(),
  ),
  hostPersonPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_messages_phone',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_filtered',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: messagesState(filter: HostMessagesFilter.unread),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_messages_filter_sheet',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostMessagesFilterCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_group_thread_event',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostGroupThreadCapture(0),
  ),
  ScreenCaptureEntry(
    id: 'host_group_thread_followers',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostGroupThreadCapture(1),
  ),
  ScreenCaptureEntry(
    id: 'host_send_chooser',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostSendChooserCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_compose_phone',
    routeIds: const <String>['hostNewMessageScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostComposeCapture(),
  ),
  hostAutomationsPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_saved_group_phone',
    routeIds: const <String>['hostSavedAudienceDetailScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostSavedGroupCapture(),
  ),
  hostHomeDashboardCapture,
  ScreenCaptureEntry(
    id: 'host_create_step_basics',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(CreateStep.basics),
        handlers: _createHandlers,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_basics_formats',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(CreateStep.basics),
        handlers: _createHandlers,
      ),
    ),
    drive: (tester) => _pressCreateControl(tester, 'create-format'),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_basics_new',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(CreateStep.basics, draft: _emptyDraft),
        handlers: _createHandlers,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_when',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        state: _createState(CreateStep.when),
        handlers: _createHandlers,
        today: _createToday,
        enableNetworkTiles: false,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_when_calendar',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        state: _createState(CreateStep.when),
        handlers: _createHandlers,
        today: _createToday,
        enableNetworkTiles: false,
        overlay: CreateCalendarSheet(
          today: _createToday,
          value: DateTime(2026, 11, 3),
          marked: [
            DateTime(2026, 11),
            DateTime(2026, 11, 4),
            DateTime(2026, 11, 7),
          ],
          onChanged: _ignore,
          onUse: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_when_multi_day',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        state: _createMultiDayState,
        handlers: _createHandlers,
        today: _createToday,
        enableNetworkTiles: false,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_when_end_date',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        state: _createMultiDayState,
        handlers: _createHandlers,
        today: _createToday,
        enableNetworkTiles: false,
        overlay: CreateCalendarSheet(
          picks: CreateCalendar.endDate,
          draft: _createMultiDayState.draft,
          today: _createToday,
          value: createEndDates(_createMultiDayState.draft)!.now,
          marked: [
            DateTime(2026, 11),
            DateTime(2026, 11, 4),
            DateTime(2026, 11, 7),
          ],
          onChanged: _ignore,
          onUse: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_tickets',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(CreateStep.tickets),
        handlers: _createHandlers,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_plan',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(CreateStep.plan),
        handlers: _createHandlers,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_plan_clear',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    includeOverlays: true,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(CreateStep.plan),
        handlers: _createHandlers,
      ),
    ),
    drive: (tester) => _pressCreateControl(tester, 'create-plan-clear'),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_plan_still_to_set',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateStepLayout(
        today: _createToday,
        state: _createState(
          CreateStep.plan,
          draft: _createDraft.copyWith(
            meetingPoint: null,
            price: null,
            itinerary: const [],
          ),
        ),
        handlers: _createHandlers,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_whats_left',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateWhatsLeftScreen(
        state: _createState(
          CreateStep.when,
          draft: _createDraft.copyWith(
            meetingPoint: null,
            price: null,
            itinerary: const [],
          ),
        ).copyWith(resumed: true, showsWhatsLeft: true),
        handlers: _createHandlers,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_step_share',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (context) => _createCapture(
      CreateShareScreen(
        state: _createState(CreateStep.share),
        handlers: _createHandlers,
        link: '${Brand.webOrigin}/lantern-lane/trivia',
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_editor_desktop',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.auditDesktop,
    builder: (context) => _createCapture(
      CreateEditorScreen(
        state: _createState(CreateStep.basics),
        handlers: _createHandlers,
        today: _createToday,
        stillToSet: const ['Pick where it is', 'Set a price, or 0 for free'],
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_today_phone',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _hostTodayCaptureOverrides(),
    builder: (context) => _hostTodayCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_medium',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.auditMedium,
    providerOverrides: _hostTodayCaptureOverrides(),
    builder: (context) => _hostTodayCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_desktop',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _hostTodayCaptureOverrides(),
    builder: (context) => _hostTodayCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_tablet',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.auditTablet,
    providerOverrides: _hostTodayCaptureOverrides(),
    builder: (context) => _hostTodayCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_home_events_list',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _hostEventsCaptureOverrides(),
    builder: (context) => _hostEventsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_menu_open',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _hostEventsCaptureOverrides(),
    builder: (context) => _hostEventsCapture(),
    drive: (tester) async {
      await tester.tap(find.byType(HostEventsMenu));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_events_medium',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.auditMedium,
    providerOverrides: _hostEventsCaptureOverrides(),
    builder: (context) => _hostEventsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_tablet',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.auditTablet,
    providerOverrides: _hostEventsCaptureOverrides(),
    builder: (context) => _hostEventsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_desktop',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _hostEventsCaptureOverrides(),
    builder: (context) => _hostEventsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_forms_phone',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_forms_phone']!(),
  ),
  ScreenCaptureEntry(
    id: 'host_applications_phone',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_applications_phone']!(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_new_phone',
    routeIds: const <String>['hostFormTemplatesScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_form_new_phone']!(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_phone',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_form_phone']!(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_builder_phone',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_form_builder_phone']!(),
  ),
  ScreenCaptureEntry(
    id: 'host_form_share_phone',
    routeIds: const <String>['hostFormShareScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_form_share_phone']!(),
  ),
  hostResponsesPhoneCapture,
  hostResponsePhoneCapture,
  ScreenCaptureEntry(
    id: 'host_offer_phone',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostFormsCaptures['host_offer_phone']!(),
  ),
  ScreenCaptureEntry(
    id: 'host_offer_request_failed',
    routeIds: const <String>['hostResponseOfferScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => hostOfferCapture(requestFailed: true),
  ),
  hostDoorArrivingCapture,
  hostDoorInCapture,
  ScreenCaptureEntry(
    id: 'host_door_asked',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: doorCaptureOverrides(),
    builder: (context) => doorCapture(filter: DoorFilter.asked),
  ),
  ScreenCaptureEntry(
    id: 'host_door_scan_checked_in',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: doorCaptureOverrides(),
    builder: (context) => _doorScanCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_door_tablet_landscape',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.auditTabletLandscape,
    providerOverrides: doorCaptureOverrides(),
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_live_now_phone',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostLiveCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: hostLiveNowCapture()),
  ),
  hostLiveNowTabletCapture,
  hostLiveNeedsPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_live_needs_tablet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostLiveCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: hostLiveNeedsCapture()),
  ),
  hostLiveScoresPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_live_scores_tablet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostLiveCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: hostLiveScoresCapture()),
  ),
  hostFormatsCourtsSetupPhoneCapture,
  hostFormatsCourtsPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_formats_courts_tablet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostFormatsCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: hostFormatsCourtsCapture()),
  ),
  hostFormatsMixPhoneCapture,
  hostFormatsCrawlPhoneCapture,
  hostFormatsCrawlChangePhoneCapture,
  hostFormatsCrawlMovePhoneCapture,
  hostFormatsPodsPhoneCapture,
  hostFormatsRulesPhoneCapture,
  hostInsightsPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_event_report_phone',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    precache: _eventScenePhotoAssetImages,
    providerOverrides: _hostReportCaptureOverrides(),
    builder: (context) => _hostReportCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_report_photos_phone',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    precache: _eventScenePhotoAssetImages,
    providerOverrides: [
      ..._hostReportCaptureOverrides(),
      eventPhotosControllerProvider.overrideWith2(
        (_) => _HostReportUploadingPhotosController(),
      ),
    ],
    builder: (context) => _hostReportCapture(),
    drive: _driveHostReportToPhotos,
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_phone',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => HostRoutedShellCapture(
      initialLocation: '/host/organizer',
      activeIndex: 4,
      child: organizerTabCapture(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_page_phone',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => organizerPageEditCapture(),
  ),
  hostOrganizerPaymentsPhoneCapture,
  hostOrganizerTeamPhoneCapture,
  ScreenCaptureEntry(
    id: 'host_organizer_settings_phone',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => organizerSettingsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_home_switcher_cohost',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      hostedOrganizers: HostOperationsFixtures.organizers,
      ownedOrganizers: [
        HostOperationsFixtures.primaryOrganizer,
        HostOperationsFixtures.dinnerOrganizer,
      ],
    ),
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostTodayScreen(initialOrganizerId: 'design-host-cohost-club'),
    ),
    includeOverlays: true,
    drive: (tester) => _openOrganizerSwitcher(
      tester,
      organizers: HostOperationsFixtures.organizers,
      selectedOrganizerId: 'design-host-cohost-club',
    ),
    cleanup: _closeOrganizerSwitcher,
  ),
  ScreenCaptureEntry(
    id: 'host_home_long_club_names',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      hostedOrganizers: [
        _hostHomeLongNameOwnerOrganizer,
        _hostHomeLongNameCoHostedOrganizer,
      ],
      ownedOrganizers: [_hostHomeLongNameOwnerOrganizer],
      organizerEvents: {
        _hostHomeLongNameOwnerOrganizer.id: AsyncData<List<Event>>([
          _hostHomeLongNameEvent,
        ]),
        _hostHomeLongNameCoHostedOrganizer.id: const AsyncData<List<Event>>([]),
      },
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: HostTodayScreen(
        initialOrganizerId: _hostHomeLongNameOwnerOrganizer.id,
      ),
    ),
    includeOverlays: true,
    drive: (tester) => _openOrganizerSwitcher(
      tester,
      organizers: [
        _hostHomeLongNameOwnerOrganizer,
        _hostHomeLongNameCoHostedOrganizer,
      ],
      selectedOrganizerId: _hostHomeLongNameOwnerOrganizer.id,
    ),
    cleanup: _closeOrganizerSwitcher,
  ),
  ScreenCaptureEntry(
    id: 'host_home_signed_out',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData<String?>(null)),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_clubs_loading',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      hostedOrganizersAsync: const AsyncLoading<List<Organizer>>(),
      ownedOrganizersAsync: const AsyncLoading<List<Organizer>>(),
    ),
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_clubs_error',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      hostedOrganizersAsync: AsyncError<List<Organizer>>(
        StateError('Capture host home clubs failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_clubs_offline',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      hostedOrganizersAsync: AsyncError<List<Organizer>>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_empty_clubs',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizers: const <Organizer>[],
        ownedOrganizers: const <Organizer>[],
      ),
      // They came back from the landing, so Today no longer sends them there.
      hostLandingRoutedProvider.overrideWithBuild((ref, notifier) => true),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_events_loading',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      organizerEvents: {
        HostOperationsFixtures.primaryOrganizer.id:
            const AsyncLoading<List<Event>>(),
      },
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: HostTodayScreen(
        initialOrganizerId: HostOperationsFixtures.primaryOrganizer.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_home_events_error',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      organizerEvents: {
        HostOperationsFixtures.primaryOrganizer.id: AsyncError<List<Event>>(
          StateError('Capture host home events failed'),
          StackTrace.empty,
        ),
      },
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: HostTodayScreen(
        initialOrganizerId: HostOperationsFixtures.primaryOrganizer.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_home_events_offline',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      organizerEvents: {
        HostOperationsFixtures.dinnerOrganizer.id: AsyncError<List<Event>>(
          obviousOfflineException(),
          StackTrace.empty,
        ),
      },
    ),
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostTodayScreen(initialOrganizerId: 'design-host-table-club'),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_home_cohost_empty_events',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(
      hostedOrganizers: [HostOperationsFixtures.coHostedOrganizer],
      ownedOrganizers: const <Organizer>[],
    ),
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostTodayScreen(initialOrganizerId: 'design-host-cohost-club'),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_home_text_scale_2',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: hostOperationsProviderOverrides(),
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_reduced_motion',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: hostOperationsProviderOverrides(),
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_home_light_dark',
    routeIds: const <String>['hostHomeScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostOperationsProviderOverrides(),
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: HostTodayScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_management',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => HostRoutedShellCapture(
      initialLocation: '/host/organizer',
      activeIndex: 4,
      child: organizerTabCapture(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_media_summary',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPageEditCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_signed_out',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData<String?>(null)),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: OrganizerScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_loading',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizersAsync: const AsyncLoading<List<Organizer>>(),
        ownedOrganizersAsync: const AsyncLoading<List<Organizer>>(),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: OrganizerScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_error',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        ownedOrganizersAsync: AsyncError<List<Organizer>>(
          StateError('Capture host clubs failed'),
          StackTrace.empty,
        ),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: OrganizerScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_offline',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        ownedOrganizersAsync: AsyncError<List<Organizer>>(
          obviousOfflineException(),
          StackTrace.empty,
        ),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: OrganizerScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_empty',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizers: const <Organizer>[],
        ownedOrganizers: const <Organizer>[],
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        const AppRoleCapture(role: AppRole.host, child: OrganizerScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_cohost_edit',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [HostOperationsFixtures.coHostedOrganizer],
        ownedOrganizers: const <Organizer>[],
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: organizerManagerPageEditCapture(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_inline_edit_pending',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostOrganizersMutationCapture(
      mode: _HostOrganizersMutationCaptureMode.inlinePending,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerPageEditCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_inline_edit_error',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostOrganizersMutationCapture(
      mode: _HostOrganizersMutationCaptureMode.inlineError,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerPageEditCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_inline_edit_offline',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostOrganizersMutationCapture(
      mode: _HostOrganizersMutationCaptureMode.inlineOffline,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerPageEditCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_insights_report',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(),
      ...organizerCaptureOverrides(),
      hostInsightsAllTimeProvider('design-host-sea-face').overrideWithValue(
        const HostInsightsAllTime(
          followers: 1428,
          rating: 4.8,
          reviewCount: 48,
          toAnswer: 3,
          eventsHosted: 64,
          showsCameBack: true,
          cameBack: 117,
        ),
      ),
    ],
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostInsightsScreen(initialOrganizerId: 'design-host-sea-face'),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_insights_loading',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(),
      ...organizerCaptureOverrides(),
      // The report never answers; the controller is held loading directly.
      hostInsightsControllerProvider.overrideWith(
        (ref, request) => HostInsightsState.loading(request.range),
      ),
      // What the page counts beside the report is on its way too.
      watchReviewsForOrganizerProvider.overrideWith(
        (ref, organizerId) => const Stream.empty(),
      ),
      hostedEventCountProvider.overrideWith(
        (ref, organizerId) => Completer<int>().future,
      ),
      hostCrmSummaryProvider.overrideWith(
        (ref, organizerId) => Completer<HostCrmSummary>().future,
      ),
      watchOrganizerProvider('design-host-sea-face').overrideWith(
        (ref) => Stream.value(HostOperationsFixtures.primaryOrganizer),
      ),
    ],
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostInsightsScreen(initialOrganizerId: 'design-host-sea-face'),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_insights_error',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        analyticsRepository: HostFixtureAnalyticsRepository(
          error: StateError('Capture host analytics failed'),
        ),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostInsightsScreen(initialOrganizerId: 'design-host-sea-face'),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_insights_offline',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        analyticsRepository: HostFixtureAnalyticsRepository(
          error: obviousOfflineException(),
        ),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) => const AppRoleCapture(
      role: AppRole.host,
      child: HostInsightsScreen(initialOrganizerId: 'design-host-sea-face'),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_loading',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: const AsyncLoading<HostFormPaymentSetupState>(),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_ready',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(payment: organizerCapturePaymentReady),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_restricted',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(
            setup: razorpaySetup(
              ready: false,
              lastErrorCode: 'account_restricted',
            ),
          ),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_error',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncError<HostFormPaymentSetupState>(
          StateError('Capture payout status failed'),
          StackTrace.empty,
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_offline',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncError<HostFormPaymentSetupState>(
          obviousOfflineException(),
          StackTrace.empty,
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_setup_pending',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(
            setup: razorpaySetup(connected: false),
            pending: true,
          ),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_setup_error',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(
            setup: razorpaySetup(connected: false),
            error: StateError('Capture payout setup failed'),
          ),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_setup_offline',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(
            setup: razorpaySetup(connected: false),
            error: obviousOfflineException(),
          ),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_refresh_pending',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(setup: razorpaySetup(), pending: true),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_refresh_error',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(
            setup: razorpaySetup(),
            error: StateError('Capture payout refresh failed'),
          ),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_payout_refresh_offline',
    routeIds: const <String>['hostOrganizerPaymentsScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
      ),
      ...organizerCaptureOverrides(
        payment: AsyncData(
          HostFormPaymentSetupState(
            setup: razorpaySetup(),
            error: obviousOfflineException(),
          ),
        ),
      ),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerPaymentsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_team_pending',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostOrganizersMutationCapture(
      mode: _HostOrganizersMutationCaptureMode.teamPending,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerHostAccessCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_team_error',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostOrganizersMutationCapture(
      mode: _HostOrganizersMutationCaptureMode.teamError,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerHostAccessCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_team_offline',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostOrganizersMutationCapture(
      mode: _HostOrganizersMutationCaptureMode.teamOffline,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerHostAccessCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_text_scale_2',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerTabCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_reduced_motion',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerTabCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_light_dark',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerTabCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_active_profile',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_text_scale_2',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_reduced_motion',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_fallback_profile',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizers: [organizerCaptureOrganizer],
        ownedOrganizers: [organizerCaptureOrganizer],
        hostProfile: const AsyncData<HostProfile?>(null),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_clubs_loading',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizersAsync: const AsyncLoading<List<Organizer>>(),
        ownedOrganizersAsync: const AsyncLoading<List<Organizer>>(),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_clubs_error',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizersAsync: AsyncError<List<Organizer>>(
          StateError('Capture hosted clubs failed'),
          StackTrace.empty,
        ),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_clubs_offline',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ...hostOperationsProviderOverrides(
        hostedOrganizersAsync: AsyncError<List<Organizer>>(
          obviousOfflineException(),
          StackTrace.empty,
        ),
      ),
      ...organizerCaptureOverrides(),
    ],
    builder: (context) =>
        AppRoleCapture(role: AppRole.host, child: organizerSettingsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_team_inline_profile_edit',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: organizerProfileEditCapture(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_team_save_profile_pending',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostProfileMutationCapture(
      mode: _HostProfileMutationCaptureMode.savePending,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerProfileEditCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_team_save_profile_error',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostProfileMutationCapture(
      mode: _HostProfileMutationCaptureMode.saveError,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerProfileEditCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_team_save_profile_offline',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostProfileMutationCapture(
      mode: _HostProfileMutationCaptureMode.saveOffline,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerProfileEditCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_team_sign_out_error',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostProfileMutationCapture(
      mode: _HostProfileMutationCaptureMode.signOutError,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerSettingsCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_team_sign_out_offline',
    routeIds: const <String>['hostOrganizerTeamScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerCaptureOverrides(),
    builder: (context) => _HostProfileMutationCapture(
      mode: _HostProfileMutationCaptureMode.signOutOffline,
      child: AppRoleCapture(
        role: AppRole.host,
        child: organizerSettingsCapture(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_moment_new',
    routeIds: const <String>['hostAppEventMomentsScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (context) => OrganizerMomentEditScreen(
      scope: const OrganizerMomentScope.event('event-capture'),
      onSaved: () {},
      onCancel: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_sign_in',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.claudePhone390,
    precache: _authHostBrandImages,
    providerOverrides: hostOnboardingSignInOverrides(),
    builder: (context) => hostOnboardingSignInCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_code',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.claudePhone390,
    precache: _authHostBrandImages,
    providerOverrides: hostOnboardingCodeOverrides(),
    builder: (context) => hostOnboardingCodeCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_start_page',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostOnboardingSetupOverrides(HostSetupStep.start),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_details',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostOnboardingSetupOverrides(HostSetupStep.details),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_payments',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostOnboardingSetupOverrides(HostSetupStep.payments),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_done',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostOnboardingSetupOverrides(HostSetupStep.done),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_create_route_loading',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(
      organizerValue: const AsyncLoading<Organizer?>(),
    ),
    builder: (context) =>
        CreateRouteScreen(organizerId: _dashboardHostOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_create_route_error',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(
      organizerValue: AsyncError<Organizer?>(
        StateError('Capture Host Create Event club failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        CreateRouteScreen(organizerId: _dashboardHostOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_create_route_offline',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(
      organizerValue: AsyncError<Organizer?>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        CreateRouteScreen(organizerId: _dashboardHostOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_create_not_found',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(
      organizerValue: const AsyncData<Organizer?>(null),
    ),
    builder: (context) =>
        CreateRouteScreen(organizerId: _dashboardHostOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_create_unauthorized',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(
      uid: HostOperationsFixtures.guestUid,
    ),
    builder: (context) => CreateRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      arguments: HostCreateEventRouteArguments(
        initialOrganizer: _dashboardHostOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_initial_club_extra',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(
      uid:
          _dashboardHostOrganizer.ownerOrPrimaryHostUserId ??
          HostOperationsFixtures.hostUid,
      organizerValue: const AsyncLoading<Organizer?>(),
    ),
    builder: (context) => CreateRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      arguments: HostCreateEventRouteArguments(
        initialOrganizer: _dashboardHostOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_create_map_picker_offline',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostCreateEventProviderOverrides(),
    builder: (context) => LocationPickerScreen(
      countryIsoCode: 'IN',
      initialCenter: const LocationCoordinate(19.076, 72.8777),
      initialSearchQuery: 'Harbour Line Social',
      initialSearchError: obviousOfflineException(),
      usePlatformMapView: false,
      loadMapTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_route_loading',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      organizerValue: const AsyncLoading<Organizer?>(),
      eventValue: const AsyncLoading<Event?>(),
    ),
    builder: (context) => EditEventRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      eventId: _dashboardEditableHostEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_route_error',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      organizerValue: AsyncError<Organizer?>(
        StateError('Capture Host Edit Event club failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EditEventRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      eventId: _dashboardEditableHostEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_offline',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      organizerValue: AsyncError<Organizer?>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EditEventRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      eventId: _dashboardEditableHostEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_not_found',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      eventValue: const AsyncData<Event?>(null),
    ),
    builder: (context) => EditEventRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      eventId: _dashboardEditableHostEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_unauthorized',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      uid: HostOperationsFixtures.guestUid,
    ),
    builder: (context) => EditEventRouteScreen(
      organizerId: _dashboardHostOrganizer.id,
      eventId: _dashboardEditableHostEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_schedule_locked',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardScheduleLockedHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardScheduleLockedHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
    drive: _verifyScheduleLockedCapture,
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_cancelled',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardCancelledHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardCancelledHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_private_access_loading',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardPrivateAccessHostEvent,
      privateAccessValue: const AsyncLoading<EventPrivateAccess?>(),
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardPrivateAccessHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_validation_error',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardValidationHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardValidationHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
    drive: _driveEditValidationCapture,
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_location_selected',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardPinnedLocationHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardPinnedLocationHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_submit_pending',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardEditableHostEvent,
    ),
    builder: (context) => _HostEditEventMutationCapture(
      mode: _HostEditEventMutationCaptureMode.submitPending,
      child: EditEventScreen(
        organizer: _dashboardHostOrganizer,
        event: _dashboardEditableHostEvent,
        enableNetworkTiles: false,
        now: () => _captureNow,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_submit_error',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardEditableHostEvent,
    ),
    builder: (context) => _HostEditEventMutationCapture(
      mode: _HostEditEventMutationCaptureMode.submitError,
      child: EditEventScreen(
        organizer: _dashboardHostOrganizer,
        event: _dashboardEditableHostEvent,
        enableNetworkTiles: false,
        now: () => _captureNow,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_text_scale_2',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    textScale: 2,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardEditableHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardEditableHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_reduced_motion',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardEditableHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardEditableHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_light_dark',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostEditEventProviderOverrides(
      event: _dashboardEditableHostEvent,
    ),
    builder: (context) => EditEventScreen(
      organizer: _dashboardHostOrganizer,
      event: _dashboardEditableHostEvent,
      enableNetworkTiles: false,
      now: () => _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_start',
    routeIds: const <String>['hostEventRehearsalStartScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: [
      eventRehearsalEntryProvider('capture-club', null).overrideWith(
        (ref) async => EventRehearsalEntryData(
          organizerDefaults: const OrganizerHostDefaults(),
          events: const [],
          initialConfiguration: EventRehearsalConfiguration.defaults(
            organizerDefaults: const OrganizerHostDefaults(),
          ),
        ),
      ),
    ],
    builder: (context) =>
        const HostEventRehearsalStartScreen(organizerId: 'capture-club'),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_practice_console',
    routeIds: const <String>['hostEventRehearsalPracticeScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: [
      eventRehearsalProvider('capture-rehearsal').overrideWith(
        (ref) => Stream.value(_eventRehearsalRuntimeCaptureBootstrap()),
      ),
    ],
    builder: (context) => const HostRehearsalPracticeScreen(
      organizerId: 'capture-club',
      sessionId: 'capture-rehearsal',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_practice_tools',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: [
      eventRehearsalProvider('capture-rehearsal').overrideWith(
        (ref) => Stream.value(_eventRehearsalRuntimeCaptureBootstrap()),
      ),
    ],
    builder: (context) => const HostRehearsalPracticeToolsScreen(
      organizerId: 'capture-club',
      sessionId: 'capture-rehearsal',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_manage_route_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostManageRouteProviderOverrides(
      organizerValue: const AsyncLoading<Organizer?>(),
      eventValue: const AsyncLoading<Event?>(),
    ),
    builder: (context) => _hostManageRouteCapture(includeInitialEvent: false),
  ),
  ScreenCaptureEntry(
    id: 'host_manage_route_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostManageRouteProviderOverrides(
      organizerValue: AsyncError<Organizer?>(
        StateError('Capture Host Manage club failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _hostManageRouteCapture(includeInitialEvent: false),
  ),
  ScreenCaptureEntry(
    id: 'host_manage_route_offline',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostManageRouteProviderOverrides(
      organizerValue: AsyncError<Organizer?>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _hostManageRouteCapture(includeInitialEvent: false),
  ),
  ScreenCaptureEntry(
    id: 'host_manage_not_found',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostManageRouteProviderOverrides(
      eventValue: const AsyncData<Event?>(null),
    ),
    builder: (context) => _hostManageRouteCapture(includeInitialEvent: false),
  ),
  ScreenCaptureEntry(
    id: 'host_manage_unauthorized',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostManageRouteProviderOverrides(
      uid: HostOperationsFixtures.guestUid,
    ),
    builder: (context) => _hostManageRouteCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_live_room_workspace',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.iphone17Pro,
    // Room is one of the console's views; the capture holds animations
    // still.
    disableAnimations: true,
    providerOverrides: [
      ...quietLiveRoomReads(),
      uidProvider.overrideWith((ref) => Stream.value(captureViewerUid)),
      watchUserProfileProvider.overrideWith(
        (ref) => Stream.value(captureViewer),
      ),
      watchEventProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith((ref) => Stream.value(_hostLiveRoomReferenceEvent)),
      eventParticipationRepositoryProvider.overrideWithValue(
        _hostLiveReferenceParticipationRepository,
      ),
      watchEventAttendeesProvider(_hostLiveRoomReferenceEvent.id).overrideWith(
        (ref) => Stream.value(_hostLiveReferenceOperationalAttendees),
      ),
      publicProfileRepositoryProvider.overrideWithValue(
        _hostLiveReferencePublicProfileRepository,
      ),
      watchEventSuccessPlanProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith((ref) => Stream.value(_hostLiveRoomReferencePlan)),
      watchEventSuccessSelectedLayoutProvider(
        organizerId: _hostLiveRoomReferenceEvent.organizerId,
        layoutId: _hostLiveRoomReferenceLayout.layoutId,
      ).overrideWith((ref) => Stream.value(_hostLiveRoomReferenceLayout)),
      watchEventParticipationRosterProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith((ref) => Stream.value(_hostLiveRoomRoster)),
      watchEventSuccessAssignmentsProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith((ref) => Stream.value(_hostLiveRoomAssignments)),
      watchEventSuccessRotationAssignmentsProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith((ref) => Stream.value(const <EventSuccessAssignment>[])),
      watchEventSuccessPreferencesProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith((ref) => Stream.value(const <EventSuccessPreference>[])),
      watchEventSuccessWingmanRequestsProvider(
        _hostLiveRoomReferenceEvent.id,
      ).overrideWith(
        (ref) => Stream.value(const <EventSuccessWingmanRequest>[]),
      ),
    ],
    builder: (context) => HostLiveScreen(
      organizer: _hostLiveReferenceOrganizer,
      event: _hostLiveRoomReferenceEvent,
      onBack: () {},
      onOpenGuests: () {},
      initialView: HostLiveView.room,
      now: _hostLiveRoomReferenceEvent.startTime.add(
        const Duration(minutes: 55),
      ),
    ),
  ),
  hostLiveConsoleCapture,
  hostPostEventReportCapture,
  hostLivePhoneCollegesCapture,
  hostLivePhoneCommunitiesCapture,
  hostLivePhoneCreatorsCapture,
  hostLivePhoneFacilitiesCapture,
  hostLivePhoneOutdoorsCapture,
  hostLivePhoneRacketSportsCapture,
  hostLivePhoneRunsCapture,
  hostLivePhoneStudiosCapture,
  hostLivePhoneSuppersCapture,
  hostLivePhoneTeamsCapture,
  hostLivePhoneWorkshopsCapture,
  hostLivePhoneQuizCapture,
  hostSeatingSupperCapture,
  hostGroupsBackTrekCapture,
  hostGroupsBackRunCapture,
  hostCrawlSweepCapture,
  hostMixTeamsCapture,
  hostRulesSupperCapture,
  hostRulesQuizCapture,
  hostRulesTeamsCapture,
  hostDoorWorkshopCapture,
  hostDoorRunCapture,
  hostDoorSupperCapture,
  hostDoorCrawlCapture,
  hostResponseWorkshopCapture,
  hostResponseTrekCapture,
  hostResponseCommitteeCapture,
  hostResponsesCommitteeCapture,
  hostCreateOutdoorsCapture,
  hostCreateWorkshopsCapture,
  hostCreateCreatorsCapture,
  hostCreateBrandsCapture,
  hostOffsiteArrivalsCapture,
  hostOffsiteHotelDeskCapture,
  hostEventsCommunityCapture,
  hostReportRunCapture,
  hostReportCourtsCapture,
  hostReportSupperCapture,
  hostCreateCollegesCapture,
  hostCreateCommunitiesCapture,
  hostCreateNightlifeCapture,
  hostCreateRacketSportsCapture,
  hostCreateRunsCapture,
  hostCreateStudiosCapture,
  hostCreateSuppersCapture,
  hostCreateTeamsCapture,
  hostCreateVenuesCapture,
  hostPostEventReportMoreCapture,

  ScreenCaptureEntry(
    id: 'host_form_overview',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) => HostFormScreen(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
      formId: 'saturday-social-application',
    ),
    providerOverrides: [
      ..._audienceCaptureFormOverrides(published: true),
      hostFormAnalyticsProvider.overrideWith(
        (ref, request) => Stream.value(formAnalytics),
      ),
    ],
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_form_questions_phone',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) => HostFormQuestionsScreen(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
      formId: 'saturday-social-application',
    ),
    providerOverrides: _audienceCaptureFormOverrides(),
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_form_settings',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) => HostFormSettingsScreen(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
      formId: 'saturday-social-application',
    ),
    providerOverrides: _audienceCaptureFormOverrides(),
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_form_preview',
    routeIds: const <String>['hostFormPreviewScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) => HostFormPreviewScreen(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
      formId: 'saturday-social-application',
    ),
    providerOverrides: _audienceCaptureFormOverrides(),
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_form_automations',
    routeIds: const <String>['hostFormAutomationsScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) =>
        const HostFormAutomationsScreen(organizerId: 'org_1', formId: 'form_1'),
    providerOverrides: _audienceCaptureAutomationOverrides(),
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_audience_automations',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) => const HostFormAutomationsScreen(organizerId: 'org_1'),
    providerOverrides: _audienceCaptureAutomationOverrides(),
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_automation_editor',
    routeIds: const <String>['hostFormAutomationsScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) =>
        const HostFormAutomationsScreen(organizerId: 'org_1', formId: 'form_1'),
    providerOverrides: _audienceCaptureAutomationOverrides(),
    includeOverlays: true,
    drive: (tester) async {
      await tester.tap(find.byKey(const ValueKey('automation-create')));
      await pumpFeatureUi(tester);
    },
  ),
  hostApplicationDetailCapture,
  hostApplicationSupperCapture,
  ScreenCaptureEntry(
    id: 'host_customer_add',
    routeIds: const <String>['hostAddCustomerScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostShellCaptureOverrides(
      HostOperationsFixtures.hostUid,
    ),
    builder: (context) => HostAddPersonScreen(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_add_person',
    routeIds: const <String>['hostAddCustomerScreen'],
    device: CaptureDevice.iphone17Pro,
    builder: (_) => const HostAddPersonScreen(organizerId: 'org_1'),
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_form_builder_draft',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: [
      hostFormEditorControllerProvider(
        HostOperationsFixtures.primaryOrganizer.id,
        'saturday-social-application',
      ).overrideWith(() => _CaptureHostFormEditorController()),
    ],
    builder: (context) => HostFormQuestionsScreen(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
      formId: 'saturday-social-application',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_queries',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: [
      ...hostShellCaptureOverrides(
        HostOperationsFixtures.hostUid,
        unreadCount: 1,
      ),
      ...hostPeopleCaptureOverrides(
        messages: messagesEventState(),
        messagesScope: messagesEventScope,
      ),
    ],
    builder: (context) => HostRoutedShellCapture(
      initialLocation: '/host/inbox',
      activeIndex: 3,
      child: hostMessagesCapture(scope: messagesEventScope),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_messaging_campaigns',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostSendsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_uid_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      organizer: const HostPeopleOrganizer(scope: HostPeopleScope.loading),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_loading',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: const HostMessagesState(status: HostMessagesStatus.loading),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: messagesErrorState(StateError('Capture host inbox failed')),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_offline',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: messagesErrorState(
        _matchesOfflineException(action: 'load host inbox'),
      ),
    ),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_empty',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(messages: messagesEmptyState),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_prospective',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: messagesEventState(
        segment: HostInboxAudienceSegment.prospective,
      ),
      messagesScope: messagesEventScope,
      messagesSegment: HostInboxAudienceSegment.prospective,
    ),
    builder: (context) => hostMessagesCapture(
      scope: messagesEventScope,
      segment: HostInboxAudienceSegment.prospective,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_general',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: messagesGeneralState(),
      messagesScope: const HostInboxScope.general(),
    ),
    builder: (context) =>
        hostMessagesCapture(scope: const HostInboxScope.general()),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_roster_no_threads',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(
      messages: messagesEventState(withThreads: false),
      messagesScope: messagesEventScope,
    ),
    builder: (context) => hostMessagesCapture(scope: messagesEventScope),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_broadcast_composer',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostComposeCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_broadcast_pending',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) =>
        hostComposeSendCapture(HostComposeCaptureSend.pending),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_broadcast_error',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostComposeSendCapture(HostComposeCaptureSend.failed),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_text_scale_2',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    textScale: 2,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_reduced_motion',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostMessagesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_inbox_light_dark',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: hostPeopleCaptureOverrides(),
    builder: (context) => hostMessagesCapture(),
  ),
];

ScreenCaptureEntry findScreenCapture(String id) {
  // Host captures speak in Host's register, as HostPlatformApp sets it.
  CatchRoot.defaultRegister = hostRegister;
  final marketing = marketingScreenCaptures[id];
  if (marketing != null) return withQuietReads(marketing());
  for (final entry in screenCaptureCatalog) {
    if (entry.id == id) return withQuietReads(entry);
  }
  throw ArgumentError.value(id, 'id', 'Unknown screen capture id.');
}
