import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/launch_access_repository.dart';
import 'package:catch_account/domain/launch_access_application.dart';
import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/data/health_activity_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_bookings/domain/weekly_activity_summary.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_connections/data/swipe_repository.dart';
import 'package:catch_connections/domain/cross_paths_invitation.dart';
import 'package:catch_connections/domain/cross_paths_suggestion.dart';
import 'package:catch_connections/domain/match.dart';
import 'package:catch_connections/domain/swipe.dart';
import 'package:catch_consumer_app/auth/auth_screen.dart';
import 'package:catch_consumer_app/calendar/calendar_screen.dart';
import 'package:catch_consumer_app/calendar/saved_events_screen.dart';
import 'package:catch_consumer_app/catches/event_recap_screen.dart';
import 'package:catch_consumer_app/catches/event_recap_view_model.dart';
import 'package:catch_consumer_app/catches/filters_screen.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_consumer_app/companion/event_success_live_effects_controller.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_explore_card.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_invitation_screen.dart';
import 'package:catch_consumer_app/explore/explore_cross_paths_provider.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_consumer_app/explore/explore_screen.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/home/activity_controller.dart';
import 'package:catch_consumer_app/home/activity_screen.dart';
import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/dashboard_screen.dart';
import 'package:catch_consumer_app/launch_access/launch_access_application_screen.dart';
import 'package:catch_consumer_app/launch_access/launch_access_controller.dart';
import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/onboarding_screen.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_consumer_app/payments/payment_history_screen.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/profile_screen.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_consumer_app/reviews/reviews_history_screen.dart';
import 'package:catch_consumer_app/reviews/reviews_history_state.dart';
import 'package:catch_consumer_app/routing/shell/consumer_tab_layout.dart';
import 'package:catch_consumer_app/settings/blocked_people_screen.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_consumer_app/settings/settings_screen.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_discovery/data/explore_recommendations_repository.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_discovery/domain/saved_event.dart';
import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_formats/domain/event_success_playbooks/modules.dart';
import 'package:catch_insights/data/user_analytics_repository.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_live/data/event_success_companion_clock.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_messaging/data/activity_notification_repository.dart';
import 'package:catch_messaging/data/conversation_repository.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/data/suvbot_repository.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:catch_pages/account/auth_session_controller.dart';
import 'package:catch_pages/account/settings_controller.dart';
import 'package:catch_pages/celebration/celebration_effects_controller.dart';
import 'package:catch_pages/chat/chat_screen.dart';
import 'package:catch_pages/chat/widgets/chat_input.dart';
import 'package:catch_pages/chat/widgets/chat_share_card.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/event/event_joined_celebration_screen.dart';
import 'package:catch_pages/event/photos/event_photo_viewer_screen.dart';
import 'package:catch_pages/event/widgets/organizer_payment_method_sheet.dart';
import 'package:catch_pages/event_map/event_location_map_screen.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_pages/inbox/match_celebration_dialog.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_pages/onboarding/setup_preferences.dart';
import 'package:catch_pages/organizer/organizer_detail_screen.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_pages/profile/public_profile_controller.dart';
import 'package:catch_pages/profile/public_profile_screen.dart';
import 'package:catch_pages/sign_in/auth_controller.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/data/onboarding_draft_repository.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_profiles/domain/onboarding_draft.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_safety/data/safety_notice_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_safety/parts/block_user_dialog.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/design_fixtures/matches_chat_surface_fixtures.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_test_support/design_fixtures/utility_surface_fixtures.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_test;
import 'package:catch_test_support/photo_uploads.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_viewer.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/shared/member_discovery_fixtures.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show
        AsyncData,
        AsyncError,
        AsyncLoading,
        AsyncValue,
        ConsumerState,
        ConsumerStatefulWidget,
        ProviderContainer,
        ProviderScope;
import 'package:flutter_test/flutter_test.dart'
    show Fake, Finder, WidgetTester, expect, find, findsOneWidget;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'entries/event_success_companion_first_hello_assigned.dart';
import 'entries/event_success_companion_micro_pod_assignment.dart';
import 'entries/guest_after_event.dart';
import 'entries/guest_book_sheet.dart';
import 'entries/guest_checked_in_quiz.dart';
import 'entries/guest_follow_host.dart';
import 'entries/guest_follow_host_follow_fragment.dart';
import 'entries/guest_follow_host_followers_fragment.dart';
import 'entries/guest_group_chat.dart';
import 'entries/guest_reminder.dart';
import 'entries/match_chat_context.dart';
import 'entries/member_event_discovery.dart';
import 'entries/you_activity.dart';
import 'entries/you_forms.dart';
import 'shared/consumer_quiet_reads.dart';
import 'shared/event_success_companion_capture.dart';
import 'shared/match_chat_fixtures.dart';
import 'shared/member_discovery_items.dart';

export 'package:catch_test_support/ui_captures/screen_capture_entry.dart';

const _organizerHeroPortraitAssetPath =
    'assets/fixtures/club_hero_portrait.jpg';

const _organizerHeroPortraitAssetImage = AssetImage(
  _organizerHeroPortraitAssetPath,
);

const _profilePortraitAssetPath = 'assets/fixtures/profile_portrait.jpg';

const _profilePortraitAssetImage = AssetImage(_profilePortraitAssetPath);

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

// Six round tables in two columns: the room behind
// `event_success_companion_room_map`.
final _companionRoomMapLayout = EventSuccessLayout(
  layoutId: 'companion-room-six-rounds',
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

final _eventDetailOrganizer = organizer_test.buildOrganizer(
  id: 'club-event-detail-capture',
  name: 'Bandra Dawn Club',
  description: 'Warm coastal starts, easy pacing, and coffee after.',
  hostUserId: 'host-mira',
  hostName: 'Mira Shah',
  tags: const ['social run', 'coffee', 'beginner'],
  memberCount: 128,
  rating: 4.8,
  reviewCount: 42,
);

final _eventDetailEvent = buildEvent(
  id: 'event-detail-member',
  organizerId: _eventDetailOrganizer.id,
  startTime: DateTime(2030, 6, 12, 7),
  endTime: DateTime(2030, 6, 12, 8, 15),
  meetingPoint: 'Carter Road Amphitheatre',
  startingPointLat: 19.0706,
  startingPointLng: 72.8223,
  locationDetails: 'Meet by the sea-facing steps',
  distanceKm: 6,
  bookedCount: 12,
  checkedInCount: 0,
  capacityLimit: 24,
  description:
      'A conversational coastal loop with regroup points, coffee after, and a host who keeps the pace social.',
);

final _eventDetailPhotoEvent = buildEvent(
  id: 'event-detail-photo',
  name: 'Thursday Evening Run',
  organizerId: _eventDetailOrganizer.id,
  startTime: DateTime(2030, 6, 13, 19, 30),
  endTime: DateTime(2030, 6, 13, 21, 30),
  meetingPoint: 'Carter Road Amphitheatre',
  startingPointLat: 19.0706,
  startingPointLng: 72.8223,
  locationDetails: 'Meet by the sea-facing steps',
  distanceKm: 6,
  priceInPaise: 49900,
  bookedCount: 13,
  checkedInCount: 0,
  capacityLimit: 24,
  photoUrl: 'assets/fixtures/event_social_run.jpg',
  description:
      'A conversational coastal loop with regroup points, coffee after, and a host who keeps the pace social.',
  itinerary: const [
    EventItineraryItem(
      id: 'a',
      kind: EventItineraryKind.gather,
      offsetMinutes: 0,
      title: 'Meet and warm up',
      description: 'Bags go in the van. Say hello.',
    ),
    EventItineraryItem(
      id: 'b',
      kind: EventItineraryKind.activity,
      offsetMinutes: 20,
      title: 'The loop',
      description: 'Two regroup stops, so nobody runs alone.',
      routeDistanceMeters: 6000,
    ),
    EventItineraryItem(
      id: 'c',
      kind: EventItineraryKind.activity,
      offsetMinutes: 80,
      title: 'Coffee by the sea',
    ),
  ],
).copyWith(publicRegistrationMode: EventPublicRegistrationMode.paid);

final _eventDetailNoCoordinateEvent = _eventDetailEvent.copyWith(
  id: 'event-detail-no-coordinate',
  meetingLocation: null,
  startingPointLat: null,
  startingPointLng: null,
);

final _eventDetailUser = buildUser(
  name: 'Aanya Shah',
  email: 'aanya@example.com',
  phoneNumber: '+919870000001',
);

final _eventDetailHostUser = buildUser(
  uid: 'host-mira',
  name: 'Mira Shah',
  email: 'mira@example.com',
  phoneNumber: '+919870000002',
);

final _eventDetailOrganizersRepository =
    organizer_test.FakeOrganizersRepository()
      ..organizersById[_eventDetailOrganizer.id] = _eventDetailOrganizer;

final _eventDetailFullEvent = _eventDetailEvent.copyWith(
  id: 'event-detail-full',
  bookedCount: _eventDetailEvent.capacityLimit,
  waitlistedCount: 4,
);

final _eventDetailWaitlistEvent = _eventDetailFullEvent.copyWith(
  id: 'event-detail-waitlist',
);

final _eventDetailWaitlistOfferEvent = _eventDetailFullEvent.copyWith(
  id: 'event-detail-waitlist-offer',
);

final _eventDetailPastEvent = _eventDetailEvent.copyWith(
  id: 'event-detail-past',
  startTime: DateTime(2026, 6, 1, 7),
  endTime: DateTime(2026, 6, 1, 8, 15),
);

final _eventDetailAttendedEvent = _eventDetailPastEvent.copyWith(
  id: 'event-detail-attended',
);

final _eventDetailCancelledEvent = _eventDetailEvent.copyWith(
  id: 'event-detail-cancelled',
  status: EventLifecycleStatus.cancelled,
  cancelledAt: DateTime(2030, 6, 1, 10),
  cancellationReason:
      'Heavy rain is forecast along the route. We’ll run it again next week.',
);

List<EventParticipation> _eventDetailParticipationsFor(
  Event event, {
  EventParticipation? viewerParticipation,
}) {
  return [
    ?viewerParticipation,
    for (var index = 2; index <= 13; index += 1)
      buildEventParticipation(
        event: event,
        uid: 'runner-$index',
        createdAt: DateTime(2026, 5, index.clamp(1, 28), 7),
      ),
  ];
}

FakeEventParticipationRepository _eventDetailParticipationRepositoryFor(
  Event event, {
  EventParticipation? viewerParticipation,
}) {
  return FakeEventParticipationRepository()
    ..eventParticipations[event.id] = _eventDetailParticipationsFor(
      event,
      viewerParticipation: viewerParticipation,
    );
}

final _eventDetailPublicProfileRepository = FakePublicProfileRepository()
  ..profiles = [
    buildPublicProfile(
      uid: _eventDetailUser.uid,
      name: _eventDetailUser.name,
      gender: _eventDetailUser.gender!,
    ),
    buildPublicProfile(
      uid: _eventDetailHostUser.uid,
      name: _eventDetailHostUser.name,
      gender: _eventDetailHostUser.gender!,
    ),
    for (var index = 2; index <= 13; index += 1)
      buildPublicProfile(uid: 'runner-$index', name: 'Runner $index'),
  ];

EventDetailViewModel _eventDetailCaptureViewModel({
  Event? event,
  UserProfile? userProfile,
  bool isAuthenticated = true,
  bool isHost = false,
  bool isSaved = true,
  EventParticipation? participation,
  List<Review>? reviews,
  List<Event>? moreEvents,
}) {
  final resolvedEvent = event ?? _eventDetailEvent;
  final shownReviews =
      reviews ??
      [
        buildReview(
          eventId: resolvedEvent.id,
          reviewerUserId: 'runner-2',
          reviewerName: 'Neha',
          comment: 'Warm hosting, clear route, and easy conversation.',
          createdAt: DateTime(2026, 5, 20),
        ),
      ];
  return EventDetailViewModel(
    page: buildEventPage(
      resolvedEvent,
      organizer: _eventDetailOrganizer,
      reviews: shownReviews,
      included: 'Coffee and a banana at the finish.',
      requirements: 'Ages 21 and over. Bring water and running shoes.',
      welcome: EventPageWelcome.values,
      accessibility: 'Flat, paved route.',
      moreEvents:
          moreEvents ??
          [
            // A state's own copy of the sample event is the same event.
            if (resolvedEvent.startTime != _eventDetailEvent.startTime)
              _eventDetailEvent,
            _eventDetailPhotoEvent,
            _eventDetailEvent.copyWith(
              id: 'event-detail-next',
              startTime: DateTime(2030, 6, 19, 7),
              endTime: DateTime(2030, 6, 19, 8, 15),
            ),
          ],
      verified: true,
    ),
    event: resolvedEvent,
    userProfile: userProfile ?? (isAuthenticated ? _eventDetailUser : null),
    reviews: shownReviews,
    isAuthenticated: isAuthenticated,
    isHost: isHost,
    isSaved: isSaved,
    participation: participation,
  );
}

bool _eventDetailCaptureHasPlace(EventParticipation? participation) =>
    participation?.status == EventParticipationStatus.signedUp ||
    participation?.status == EventParticipationStatus.attended;

/// The server's booking state for the capture guest, read from the same event
/// and booking the capture shows: a place, a waitlist spot or offer, a full,
/// past or cancelled event, or an open one at the event's price.
EventViewerState _eventDetailCaptureViewerState(
  Event event,
  EventParticipation? participation,
) {
  final waitlisted =
      participation?.status == EventParticipationStatus.waitlisted;
  final offer =
      waitlisted &&
      participation?.waitlistOfferStatus == EventWaitlistOfferStatus.active;
  final reason = _eventDetailCaptureHasPlace(participation) || offer
      ? null
      : event.status == EventLifecycleStatus.cancelled
      ? 'cancelled'
      : event.endTime.isBefore(_eventDetailEvent.startTime)
      ? 'past'
      : waitlisted || (event.bookedCount ?? 0) >= event.capacityLimit
      ? 'full'
      : null;
  return viewerFixture(
    eventId: event.id,
    organizerId: event.organizerId,
    price: event.priceInPaise,
    reason: reason,
    route: offer ? 'catchWaitlistOffer' : null,
    waitlisted: waitlisted,
    admission: _eventDetailCaptureHasPlace(participation)
        ? 'nativeParticipation'
        : 'none',
    attendance: participation?.status == EventParticipationStatus.attended
        ? 'attended'
        : 'notRecorded',
  );
}

Iterable _eventDetailCaptureProviderOverrides({
  Event? event,
  AsyncValue<EventDetailViewModel?>? viewModel,
  EventParticipation? viewerParticipation,
  bool includeCompanionPlan = false,
}) {
  final resolvedEvent = event ?? _eventDetailEvent;
  final resolvedViewModel =
      viewModel ??
      AsyncData(
        _eventDetailCaptureViewModel(
          event: resolvedEvent,
          participation: viewerParticipation,
        ),
      );
  final viewerUid = resolvedViewModel.value?.userProfile?.uid;
  final hasPlace = _eventDetailCaptureHasPlace(viewerParticipation);
  return [
    eventDetailViewModelProvider(
      resolvedEvent.id,
    ).overrideWith((ref) => resolvedViewModel),
    // The Host app also names the organizer, so it can open a draft.
    eventDetailViewModelProvider(
      resolvedEvent.id,
      draftOf: resolvedEvent.organizerId,
    ).overrideWith((ref) => resolvedViewModel),
    // The dock reads the signed-in guest and the server's booking state for
    // them; without both it shows its retry state instead of the booking.
    uidProvider.overrideWith((ref) => Stream.value(viewerUid)),
    if (viewerUid != null)
      eventViewerStateProvider(resolvedEvent.id, viewerUid).overrideWithValue(
        AsyncData(
          _eventDetailCaptureViewerState(resolvedEvent, viewerParticipation),
        ),
      ),
    // A guest with a place has the event chat; anyone else is refused, which
    // the section hides.
    eventChatAccessProvider(resolvedEvent.id).overrideWith(
      (ref) async => hasPlace
          ? EventChatAccess(
              eventId: resolvedEvent.id,
              title: resolvedEvent.title,
              organizerId: resolvedEvent.organizerId,
              roomStatus: 'open',
              roomRevision: 1,
              membershipStatus: 'joined',
              membershipRevision: 1,
              canManage: false,
              canJoin: true,
              canReadMessages: true,
              profileClaimRequired: false,
              termsVersion: 'event-chat-v1',
            )
          : throw const PermissionException('Book to join the event chat.'),
    ),
    paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
    eventParticipationRepositoryProvider.overrideWithValue(
      _eventDetailParticipationRepositoryFor(
        resolvedEvent,
        viewerParticipation: viewerParticipation,
      ),
    ),
    publicProfileRepositoryProvider.overrideWithValue(
      _eventDetailPublicProfileRepository,
    ),
    organizersRepositoryProvider.overrideWithValue(
      _eventDetailOrganizersRepository,
    ),
    watchEventSuccessPlanProvider(resolvedEvent.id).overrideWith(
      (ref) => Stream.value(
        includeCompanionPlan
            ? EventSuccessPlan.defaultForEvent(
                resolvedEvent,
                now: DateTime(2030, 6),
              )
            : null,
      ),
    ),
  ];
}

class _EventDetailBookingMutationCapture extends ConsumerStatefulWidget {
  const _EventDetailBookingMutationCapture({required this.mode});

  final _EventDetailBookingMutationCaptureMode mode;

  @override
  ConsumerState<_EventDetailBookingMutationCapture> createState() =>
      _EventDetailBookingMutationCaptureState();
}

class _EventDetailBookingMutationCaptureState
    extends ConsumerState<_EventDetailBookingMutationCapture> {
  /// Runs once the page is loaded: a booking that nothing on the page follows
  /// yet leaves no trace on it.
  void start() {
    _eventDetailBookingMutationResetContainer = ProviderScope.containerOf(
      context,
      listen: false,
    );
    _resetEventDetailBookingMutations();
    switch (widget.mode) {
      case _EventDetailBookingMutationCaptureMode.bookPending:
        _runPending(EventBookingController.bookMutation, true);
        break;
      case _EventDetailBookingMutationCaptureMode.bookSuccess:
        _runSuccess(EventBookingController.bookMutation, true);
        break;
      case _EventDetailBookingMutationCaptureMode.bookError:
        unawaited(
          _runError(EventBookingController.bookMutation, 'booking failed'),
        );
        break;
      case _EventDetailBookingMutationCaptureMode.cancelPending:
        _runPending<void>(EventBookingController.cancelMutation, null);
        break;
      case _EventDetailBookingMutationCaptureMode.cancelSuccess:
        _runSuccess<void>(EventBookingController.cancelMutation, null);
        break;
      case _EventDetailBookingMutationCaptureMode.cancelError:
        unawaited(
          _runError(EventBookingController.cancelMutation, 'cancel failed'),
        );
        break;
    }
  }

  void _resetEventDetailBookingMutations() {
    EventBookingController.bookMutation.reset(ref);
    EventBookingController.cancelMutation.reset(ref);
  }

  // A mutation runs only with a callback of its own result type.
  void _runPending<T>(Mutation<T> mutation, T result) {
    final completer = Completer<void>();
    _eventDetailBookingMutationPendingCompleter = completer;
    unawaited(
      mutation.run(ref, (_) async {
        await completer.future;
        return result;
      }),
    );
  }

  void _runSuccess<T>(Mutation<T> mutation, T result) {
    unawaited(
      mutation.run(ref, (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return result;
      }),
    );
  }

  Future<void> _runError<T>(Mutation<T> mutation, String message) async {
    try {
      await mutation.run(ref, (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        throw StateError(message);
      });
    } on StateError {
      // The screen shows it.
    }
  }

  @override
  Widget build(BuildContext context) {
    return EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    );
  }
}

enum _EventDetailBookingMutationCaptureMode {
  bookPending,
  bookSuccess,
  bookError,
  cancelPending,
  cancelSuccess,
  cancelError,
}

/// Giving a place back, and what goes wrong with it, shows on the sheet that
/// has the button.
Future<void> _driveEventDetailCancelMutation(WidgetTester tester) async {
  tester.widget<EventDetailBody>(find.byType(EventDetailBody)).onManage!();
  await pumpFeatureUi(tester);
  await _driveEventDetailBookingMutation(tester);
}

Future<void> _driveEventDetailBookingMutation(WidgetTester tester) async {
  tester
      .state<_EventDetailBookingMutationCaptureState>(
        find.byType(_EventDetailBookingMutationCapture),
      )
      .start();
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

Completer<void>? _eventDetailBookingMutationPendingCompleter;

ProviderContainer? _eventDetailBookingMutationResetContainer;

Future<void> _cleanupEventDetailBookingMutationPending(
  WidgetTester tester,
) async {
  final completer = _eventDetailBookingMutationPendingCompleter;
  _eventDetailBookingMutationPendingCompleter = null;
  if (completer != null && !completer.isCompleted) {
    completer.complete();
    await tester.pump();
  }
  await _cleanupEventDetailBookingMutationState(tester);
}

Future<void> _cleanupEventDetailBookingMutationState(
  WidgetTester tester,
) async {
  final container = _eventDetailBookingMutationResetContainer;
  _eventDetailBookingMutationResetContainer = null;
  if (container == null) return;
  EventBookingController.bookMutation.reset(container);
  EventBookingController.cancelMutation.reset(container);
}

EventParticipation _buildEventDetailSignedUpParticipation(Event event) =>
    buildEventParticipation(
      event: event,
      uid: _eventDetailUser.uid,
      createdAt: DateTime(2026, 5, 8, 7),
    );

EventParticipation _buildEventDetailWaitlistedParticipation(
  Event event, {
  bool activeOffer = false,
}) => buildEventParticipation(
  event: event,
  uid: _eventDetailUser.uid,
  status: EventParticipationStatus.waitlisted,
  createdAt: DateTime(2026, 5, 8, 7),
  waitlistOfferStatus: activeOffer ? EventWaitlistOfferStatus.active : null,
  waitlistOfferedAt: activeOffer ? DateTime(2030, 6, 11, 16) : null,
  waitlistOfferExpiresAt: activeOffer ? DateTime(2030, 6, 11, 21) : null,
  waitlistOfferId: activeOffer ? 'capture-waitlist-offer' : null,
);

EventParticipation _buildEventDetailAttendedParticipation(Event event) =>
    buildEventParticipation(
      event: event,
      uid: _eventDetailUser.uid,
      status: EventParticipationStatus.attended,
      createdAt: DateTime(2026, 5, 8, 7),
    );

final _eventDetailSignedUpParticipation =
    _buildEventDetailSignedUpParticipation(_eventDetailEvent);

final _eventDetailWaitlistedParticipation =
    _buildEventDetailWaitlistedParticipation(_eventDetailWaitlistEvent);

final _eventDetailWaitlistOfferParticipation =
    _buildEventDetailWaitlistedParticipation(
      _eventDetailWaitlistOfferEvent,
      activeOffer: true,
    );

final _eventDetailAttendedParticipation =
    _buildEventDetailAttendedParticipation(_eventDetailAttendedEvent);

final _unclaimedDiscoveryOrganizer = captureFixtures
    .captureOrganizer(
      id: 'club-discovery-unclaimed',
      name: 'Open Table Collective',
      description:
          'Community-hosted suppers with a rotating organizer profile.',
      area: 'Bandra West',
      tags: const ['dinner', 'community', 'unclaimed'],
      memberCount: 42,
      rating: 4.5,
      reviewCount: 11,
      nextEventAt: DateTime(2026, 6, 14, 20),
      nextEventLabel: 'Sun 8:00 PM',
    )
    .copyWith(
      hostUserId: null,
      hostName: null,
      hostUserIds: const <String>[],
      hostProfiles: const <OrganizerHostProfile>[],
    );

final _unclaimedDiscoveryEvent = captureFixtures.captureEvent(
  id: 'event-discovery-unclaimed-supper',
  organizer: _unclaimedDiscoveryOrganizer,
  startTime: DateTime(2026, 6, 14, 20),
  meetingPoint: 'Bandra community table',
  startingPointLat: 19.0608,
  startingPointLng: 72.8365,
  activityKind: ActivityKind.dinner,
  distanceKm: 1.7,
  bookedCount: 10,
  capacityLimit: 18,
  priceInPaise: 95000,
  description:
      'A rotating host keeps the table moving without a claimed organizer account.',
);

final _unclaimedDiscoveryItems = [
  ExploreEventItem(
    event: _unclaimedDiscoveryEvent,
    organizer: _unclaimedDiscoveryOrganizer,
    distanceFromUserKm: 1.7,
  ),
];

final _exploreCrossPathsSuggestion = CrossPathsSuggestion(
  profile:
      buildPublicProfile(
        uid: 'capture-cross-paths-rhea',
        name: 'Rhea Kapoor',
        age: 29,
        gender: Gender.woman,
        bio: 'Sunset walks, small tables, and conversations worth staying for.',
      ).copyWith(
        relationshipGoal: RelationshipGoal.relationship,
        activityPreferences: const ActivityPreferences(),
      ),
  event: CrossPathsSuggestionEvent(
    eventId: memberDiscoveryEvents[2].id,
    organizerId: memberDiscoveryEvents[2].organizerId,
    startTime: memberDiscoveryEvents[2].startTime,
    endTime: memberDiscoveryEvents[2].endTime,
    meetingPoint: memberDiscoveryEvents[2].meetingPoint,
    activityKind: memberDiscoveryEvents[2].activityKind,
    photoUrl: null,
    viewerBookingStatus: CrossPathsViewerBookingStatus.canBookNow,
  ),
  reasonCodes: const [
    CrossPathsSuggestionReason.attendingEvent,
    CrossPathsSuggestionReason.bookingAvailable,
    CrossPathsSuggestionReason.mutualPreferences,
    CrossPathsSuggestionReason.showcaseReady,
  ],
  suggestionToken: 'capture-cross-paths-token-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
  tokenExpiresAt: DateTime(2031),
);

List<Object> _exploreProviderOverrides({
  AsyncValue<List<Organizer>>? sourceOrganizers,
  AsyncValue<ExploreViewModel>? viewModel,
  AsyncValue<ExploreFeedViewModel>? feed,
  String? uid = captureViewerUid,
  Set<String> joinedOrganizerIds = const <String>{},
  List<CrossPathsSuggestion>? crossPathsSuggestions,
  List<ExploreEventRecommendation> forYou = const [],
  DeviceLocation Function()? deviceLocationBuilder,
}) {
  final effectiveSourceOrganizers =
      sourceOrganizers ?? AsyncData<List<Organizer>>(memberDiscoveryOrganizers);
  final effectiveViewModel =
      viewModel ??
      AsyncData(
        ExploreViewModel.partition(
          organizers: memberDiscoveryOrganizers,
          joinedOrganizerIds: joinedOrganizerIds,
        ),
      );
  final effectiveFeed =
      feed ?? AsyncData(ExploreFeedViewModel(items: memberDiscoveryItems));

  return [
    cityListProvider.overrideWith((ref) async => memberDiscoveryCities),
    deviceLocationProvider.overrideWith(
      deviceLocationBuilder ?? CaptureDeviceLocation.new,
    ),
    uidProvider.overrideWith((ref) => Stream.value(uid)),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream.value(uid == null ? null : captureViewer),
    ),
    exploreSourceOrganizersProvider.overrideWithValue(
      effectiveSourceOrganizers,
    ),
    exploreOrganizersViewModelProvider.overrideWithValue(effectiveViewModel),
    exploreFeedViewModelProvider.overrideWithValue(effectiveFeed),
    exploreCrossPathsSuggestionsProvider.overrideWithValue(
      AsyncData(crossPathsSuggestions ?? const <CrossPathsSuggestion>[]),
    ),
    exploreRecommendationsProvider.overrideWithValue(AsyncData(forYou)),
  ];
}

/// What Explore finds for [word]: the overrides stand in for the search and
/// the filters, so they have to leave out what those would.
List<Object> _exploreMatchingProviderOverrides(String word) {
  final organizers = [
    for (final organizer in memberDiscoveryOrganizers)
      if (organizer.tags.contains(word)) organizer,
  ];
  return _exploreProviderOverrides(
    viewModel: AsyncData(
      ExploreViewModel.partition(
        organizers: organizers,
        joinedOrganizerIds: const <String>{},
      ),
    ),
    feed: AsyncData(
      ExploreFeedViewModel(
        items: [
          for (final item in memberDiscoveryItems)
            if (organizers.contains(item.organizer)) item,
        ],
      ),
    ),
  );
}

/// Three picks from the discovery fixtures, each with a different reason.
List<ExploreEventRecommendation> get _exploreForYouPicks => [
  for (final (index, reason) in const [
    ExploreRecommendationReason.nearby,
    ExploreRecommendationReason.pace,
    ExploreRecommendationReason.evening,
  ].indexed)
    ExploreEventRecommendation(
      event: memberDiscoveryItems[index].event,
      organizerName: memberDiscoveryItems[index].organizer.name,
      reason: reason,
      score: 1,
    ),
];

Future<void> _driveExploreToForYou(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('explore-for-you')),
    420,
    scrollable: findVerticalScrollable(
      within: find.byKey(const ValueKey<String>('explore-screen')),
    ),
  );
  await pumpFeatureUi(tester);
}

NetworkException _exploreOfflineException({required String action}) {
  return obviousOfflineException(
    context: BackendErrorContext(
      service: BackendService.firestore,
      action: action,
      resource: 'explore',
    ),
  );
}

Future<void> _driveExploreToCrossPaths(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('cross-paths-card-capture-cross-paths-rhea')),
    420,
    scrollable: findVerticalScrollable(
      within: find.byKey(const ValueKey<String>('explore-screen')),
    ),
  );
  await pumpFeatureUi(tester);
}

/// The Filter button sits in the search field, or in the bar on a wide window.
Future<void> _driveExploreToFilters(WidgetTester tester) async {
  final inBar = find.byKey(const ValueKey('explore-filter-button'));
  await tester.tap(
    inBar.evaluate().isNotEmpty
        ? inBar
        : find.descendant(
            of: find.byKey(const ValueKey('explore-search')),
            matching: find.byType(CatchSearchFilterButton),
          ),
  );
  await pumpFeatureUi(tester);
}

final _crossPathsInvitation = CrossPathsInvitation(
  id: 'capture-invitation',
  eventId: memberDiscoveryEvents[2].id,
  senderUid: _exploreCrossPathsSuggestion.profile.uid,
  recipientUid: captureViewerUid,
  participantIds: [_exploreCrossPathsSuggestion.profile.uid, captureViewerUid],
  status: CrossPathsInvitationStatus.pending,
  createdAt: memberDiscoveryEvents[2].startTime,
  updatedAt: memberDiscoveryEvents[2].startTime,
  expiresAt: memberDiscoveryEvents[2].startTime,
  respondedAt: null,
  cancelledAt: null,
  invalidatedAt: null,
  invalidationReason: null,
  conversationId: null,
);

class _CaptureBandraDeviceLocation extends DeviceLocation {
  @override
  Future<LocationCoordinate?> build() async =>
      const LocationCoordinate(19.064, 72.835);
}

Widget _exploreCapture({
  String? searchQuery,
  _ExploreCaptureFilterSeed seedFilters = const _ExploreCaptureFilterSeed(),
  CityData? city,
  Widget child = const ExploreScreen(),
}) {
  return _ExploreCaptureStateSeed(
    searchQuery: searchQuery,
    seedFilters: seedFilters,
    city: city,
    child: child,
  );
}

class _NoopCelebrationEffectsController extends CelebrationEffectsController {
  @override
  Future<void> play(CelebrationMomentKind kind) async {}

  @override
  Future<void> dispose() async {}
}

const _matchChatEmptyOtherProfile = PublicProfile(
  uid: 'nyc_tara_reference_001',
  name: 'Tara',
  age: 28,
  gender: Gender.woman,
  city: 'Mumbai',
  occupation: 'Producer',
  company: 'Saffron Table',
);

final _matchChatEmptyEvent = buildEvent(
  id: 'event-match-chat-empty',
  organizerId: 'club-match-chat-empty',
  startTime: DateTime(2026, 6, 14, 17),
  endTime: DateTime(2026, 6, 14, 18),
  meetingPoint: 'Bandra Fort Amphitheatre',
  startingPointLat: 19.0429,
  startingPointLng: 72.8181,
  locationDetails: 'Meet at the amphitheatre steps',
  eventFormat: const EventFormatSnapshot(
    activityKind: ActivityKind.socialRun,
    interactionModel: EventInteractionModel.pacePods,
    customActivityLabel: 'Sundowner 5K, Bandra',
  ),
  bookedCount: 16,
  checkedInCount: 14,
  capacityLimit: 24,
  description: 'A relaxed evening 5K around Bandra with an easy social finish.',
);

final _matchChatEmptyMatch = Match(
  id: 'match-chat-empty-reference',
  user1Id: matchChatViewerUid,
  user2Id: _matchChatEmptyOtherProfile.uid,
  eventIds: [_matchChatEmptyEvent.id],
  createdAt: DateTime(2026, 6, 14, 18, 45),
);

final _captureNow = DateTime(2026, 5, 31, 9);

final _filtersCaptureProfile = captureViewer.copyWith(
  interestedInGenders: const [Gender.man],
  minAgePreference: 24,
  maxAgePreference: 36,
);

List<Object> _filtersProviderOverrides({
  Stream<UserProfile?>? profileStream,
  UserProfileRepository? saves,
}) {
  return <Object>[
    watchUserProfileProvider.overrideWith(
      (ref) =>
          profileStream ?? Stream<UserProfile?>.value(_filtersCaptureProfile),
    ),
    if (saves != null) ...[
      userProfileRepositoryProvider.overrideWithValue(saves),
      errorLoggerProvider.overrideWithValue(CaptureSilentErrorLogger()),
    ],
  ];
}

/// Widens the ages and asks for women and non-binary people in place of men.
Future<void> _driveFiltersEdit(WidgetTester tester) async {
  tester
      .widget<CatchRangeInput>(find.byKey(SwipeKeys.ageRangeSlider))
      .onChanged!(const RangeValues(20, 60));
  await tester.pump();
  for (final gender in [Gender.man, Gender.woman, Gender.nonBinary]) {
    final chip = find.byKey(SwipeKeys.genderFilterChip(gender.name));
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
  }
  await pumpFeatureUi(tester);
}

Future<void> _driveFiltersReset(WidgetTester tester) async {
  await _driveFiltersEdit(tester);
  await tester.tap(find.text('Reset'));
  await pumpFeatureUi(tester);
}

Future<void> _driveFiltersSave(WidgetTester tester) async {
  await tester.tap(find.byKey(SwipeKeys.applyFiltersButton));
  await tester.pump();
  await tester.pump();
}

OrganizerFollow _captureMembership({
  required String organizerId,
  required String uid,
}) => OrganizerFollow(
  id: organizerFollowId(organizerId: organizerId, uid: uid),
  organizerId: organizerId,
  uid: uid,
  status: OrganizerFollowStatus.active,
  pushNotificationsEnabled: true,
  followedAt: DateTime(2026, 1, 12),
);

final _dashboardJoinedOrganizer = captureFixtures.captureOrganizer(
  id: 'club-dashboard-dawn',
  name: 'Bandra Dawn Club',
  description: 'Coastal loops for people who want an easy first hello.',
  area: 'Bandra',
  hostName: 'Mira',
  tags: const ['social run', 'coffee', 'beginner'],
  memberCount: 142,
  reviewCount: 48,
  nextEventAt: DateTime(2026, 6, 4, 6, 30),
  nextEventLabel: 'Thu 6:30 AM',
);

final _dashboardHostOrganizer = captureFixtures.hostDemoOrganizer();

final _dashboardSignedUpEvent = captureFixtures.captureEvent(
  id: 'event-dashboard-next',
  organizer: _dashboardJoinedOrganizer,
  startTime: DateTime(2026, 6, 4, 6, 30),
  endTime: DateTime(2026, 6, 4, 7, 40),
  meetingPoint: 'Bandra Fort gate',
  bookedCount: 18,
  capacityLimit: 24,
  description: 'A conversational dawn loop with coffee after.',
);

final _dashboardCheckInEvent = captureFixtures.captureEvent(
  id: 'event-dashboard-check-in',
  organizer: _dashboardJoinedOrganizer,
  startTime: _captureNow.add(const Duration(minutes: 5)),
  endTime: _captureNow.add(const Duration(hours: 1, minutes: 10)),
  meetingPoint: 'Bandra Fort gate',
  bookedCount: 18,
  capacityLimit: 24,
  description: 'A conversational dawn loop with coffee after.',
);

final _dashboardHostEvent = captureFixtures.hostDemoEvent(
  role: 'hostEventSetup',
  organizer: _dashboardHostOrganizer,
);

final _dashboardRecommendedEvent = captureFixtures.captureEvent(
  id: 'event-dashboard-recommended',
  organizer: memberDiscoveryOrganizers[2],
  startTime: DateTime(2026, 6, 6, 18),
  meetingPoint: 'Juhu court 2',
  activityKind: ActivityKind.pickleball,
  distanceKm: 0,
  bookedCount: 10,
  capacityLimit: 16,
  priceInPaise: 60000,
  description: 'Rotating doubles with a host who balances teams.',
);

final _dashboardSignedUpEvents = [_dashboardSignedUpEvent];
// This week near the viewer: not followed and not booked, so Home's near-you
// rail shows them.

final _dashboardNearYouEvents = [
  memberDiscoveryEvents[1].copyWith(
    id: 'event-dashboard-near-you-dinner',
    startTime: DateTime(2026, 6, 2, 20),
    endTime: DateTime(2026, 6, 2, 22),
  ),
  memberDiscoveryEvents[2].copyWith(
    id: 'event-dashboard-near-you-games',
    startTime: DateTime(2026, 6, 5, 19),
    endTime: DateTime(2026, 6, 5, 21),
  ),
];

final _dashboardSavedEvents = [
  _dashboardRecommendedEvent,
  memberDiscoveryEvents[1],
  memberDiscoveryEvents[2],
];

final _savedEventsPastOnlyEvents = [
  _dashboardRecommendedEvent.copyWith(
    id: 'event-saved-past-pickleball',
    startTime: DateTime(2026, 5, 24, 18),
    endTime: DateTime(2026, 5, 24, 19, 30),
  ),
  memberDiscoveryEvents[1].copyWith(
    id: 'event-saved-past-dinner',
    startTime: DateTime(2026, 5, 25, 20),
    endTime: DateTime(2026, 5, 25, 22),
  ),
];

final _dashboardAttendedEvents = [
  captureFixtures.captureEvent(
    id: 'event-dashboard-attended',
    organizer: _dashboardJoinedOrganizer,
    startTime: DateTime(2026, 5, 30, 7),
    endTime: DateTime(2026, 5, 30, 8, 5),
    meetingPoint: 'Carter Road Amphitheatre',
    bookedCount: 20,
    checkedInCount: 18,
    capacityLimit: 24,
    description: 'Easy miles and a coffee line that did not feel awkward.',
  ),
];

final _dashboardAfterEventFocusEvent = captureFixtures.captureEvent(
  id: 'event-dashboard-after-focus',
  organizer: _dashboardJoinedOrganizer,
  startTime: _captureNow.subtract(const Duration(hours: 3)),
  endTime: _captureNow.subtract(const Duration(hours: 2)),
  meetingPoint: 'Carter Road Amphitheatre',
  bookedCount: 20,
  checkedInCount: 18,
  capacityLimit: 24,
  description: 'Easy miles and a coffee line that did not feel awkward.',
);

final _dashboardNotifications = [
  ActivityNotification(
    id: 'notification-dashboard-match',
    uid: captureViewerUid,
    type: ActivityNotificationType.match,
    title: 'New connection',
    body: 'Maya picked you too after Sunday Table Club.',
    createdAt: DateTime(2026, 5, 31, 8, 40),
  ),
];

Stream<T> _captureLoadingStream<T>() => Stream<T>.empty();

Stream<T> _captureErrorStream<T>(String message) =>
    Stream<T>.error(StateError(message), StackTrace.empty);

final _profileCaptureTargetNoNetwork = ProfileSurfaceFixtures
    .targetPublicProfile
    .copyWith(profilePhotos: const []);

final _profileCaptureOwnNoNetwork = ProfileSurfaceFixtures.ownPublicProfile
    .copyWith(profilePhotos: const []);

final _profileSelfReferenceProfile = ProfileSurfaceFixtures.viewer.copyWith(
  name: 'Aanya',
  firstName: 'Aanya',
  lastName: '',
  displayName: 'Aanya',
  dateOfBirth: DateTime(1998, 12, 31),
  email: 'aanya@catch.test',
  instagramHandle: 'aanyaruns',
  profilePrompts: ProfileSurfaceFixtures.profilePrompts(
    perfectEvent:
        'Long run, longer brunch, and a bookshop I have no business being in.',
    weekend:
        'Gallery mornings, unhurried coffee, and a playlist that keeps the walk going.',
  ),
  profilePhotos: [
    for (final photo in ProfileSurfaceFixtures.viewer.profilePhotos)
      photo.copyWith(url: _profilePortraitAssetPath),
  ],
  city: 'Bandra',
  occupation: 'Designer',
  company: '',
  education: EducationLevel.bachelors,
  religion: Religion.jain,
  languages: const [Language.english, Language.hindi, Language.gujarati],
  activityPreferences: const ActivityPreferences(
    running: RunningPreferences(
      paceMinSecsPerKm: 320,
      paceMaxSecsPerKm: 360,
      preferredDistances: [PreferredDistance.fiveK, PreferredDistance.tenK],
      runningReasons: [RunReason.mindfulness, RunReason.social],
      preferredRunTimes: [PreferredRunTime.earlyMorning],
      version: currentRunPreferencesVersion,
    ),
  ),
);

final _publicProfileReferenceProfile = ProfileSurfaceFixtures
    .targetPublicProfile
    .copyWith(
      name: 'Aanya',
      age: 27,
      city: 'Bandra',
      occupation: 'Designer',
      profilePhotos: [
        for (final photo
            in ProfileSurfaceFixtures.targetPublicProfile.profilePhotos)
          photo.copyWith(url: _profilePortraitAssetPath),
      ],
    );

final _profileInlineSavePendingRepository = _CaptureEditableProfileRepository(
  profile: ProfileSurfaceFixtures.viewer,
);

final _profileInlineSaveErrorRepository = _CaptureEditableProfileRepository(
  profile: ProfileSurfaceFixtures.viewer,
  updateError: StateError('Save failed'),
);

final _profilePerfectRunPromptTitle = profilePromptDefinition(
  profilePromptPerfectEventId,
).title;

List<Object> _selfProfileProviderOverrides({
  Stream<UserProfile?>? profileStream,
  UserProfile? profile,
  Set<int> uploadLoadingIndices = const <int>{},
  bool useRealPhotoUploadController = false,
}) {
  final effectiveProfile = profile ?? ProfileSurfaceFixtures.viewer;
  return [
    uidProvider.overrideWithValue(
      const AsyncData<String?>(ProfileSurfaceFixtures.viewerUid),
    ),
    watchUserProfileProvider.overrideWith(
      (ref) => profileStream ?? Stream<UserProfile?>.value(effectiveProfile),
    ),
    userProfileRepositoryProvider.overrideWithValue(
      ProfileFixtureUserProfileRepository(profile: effectiveProfile),
    ),
    if (!useRealPhotoUploadController)
      photoUploadControllerProvider.overrideWithValue(
        photosUploadingAt(uploadLoadingIndices),
      ),
    userAnalyticsRepositoryProvider.overrideWithValue(
      ProfileFixtureUserAnalyticsRepository(
        report: ProfileSurfaceFixtures.analyticsReport,
      ),
    ),
    watchEventParticipationsForUserProvider(
      ProfileSurfaceFixtures.viewerUid,
    ).overrideWith((ref) => Stream.value(const <EventParticipation>[])),
    watchSavedEventsForUserProvider(
      ProfileSurfaceFixtures.viewerUid,
    ).overrideWith((ref) => Stream.value(const <SavedEvent>[])),
    watchPaymentsForUserProvider(
      ProfileSurfaceFixtures.viewerUid,
    ).overrideWith((ref) => Stream.value(UtilitySurfaceFixtures.payments)),
  ];
}

List<Object> _selfProfileUploadFailureProviderOverrides() {
  return [
    ..._selfProfileProviderOverrides(useRealPhotoUploadController: true),
    imageUploadRepositoryProvider.overrideWithValue(
      _CaptureFailingImageUploadRepository(),
    ),
    errorLoggerProvider.overrideWithValue(CaptureSilentErrorLogger()),
  ];
}

List<Object> _editableSelfProfileProviderOverrides(
  _CaptureEditableProfileRepository repository,
) {
  return [
    uidProvider.overrideWithValue(
      const AsyncData<String?>(ProfileSurfaceFixtures.viewerUid),
    ),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream<UserProfile?>.value(repository.profile),
    ),
    userProfileRepositoryProvider.overrideWithValue(repository),
    photoUploadControllerProvider.overrideWithValue(const PhotoUploadState()),
    userAnalyticsRepositoryProvider.overrideWithValue(
      ProfileFixtureUserAnalyticsRepository(
        report: ProfileSurfaceFixtures.analyticsReport,
      ),
    ),
    errorLoggerProvider.overrideWithValue(CaptureSilentErrorLogger()),
  ];
}

class _CaptureEditableProfileRepository extends Fake
    implements UserProfileRepository {
  _CaptureEditableProfileRepository({required this.profile, this.updateError});

  final UserProfile profile;
  Object? updateError;
  Completer<void>? _updateCompleter;

  void holdNextUpdate() {
    _updateCompleter = Completer<void>();
  }

  void releaseHeldUpdate() {
    final completer = _updateCompleter;
    _updateCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  @override
  Stream<UserProfile?> watchUserProfile({required String? uid}) =>
      Stream<UserProfile?>.value(uid == null ? null : profile);

  @override
  Future<UserProfile?> fetchUserProfile({required String? uid}) async =>
      uid == null ? null : profile;

  @override
  Future<void> updateUserProfile({
    required String uid,
    required UpdateUserProfilePatch patch,
    String action = 'update profile',
  }) async {
    final error = updateError;
    if (error != null) throw error;
    final completer = _updateCompleter;
    if (completer != null) {
      await completer.future;
    }
  }
}

Future<void> _driveProfileInlineSavePending(WidgetTester tester) async {
  _profileInlineSavePendingRepository.holdNextUpdate();
  await _openProfileCaptureField(tester, 'Education');
  // The choices open over a moment; a press before that hits nothing.
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 600));
  final choice = _profileCaptureChip(EducationLevel.values.first.label);
  await Scrollable.ensureVisible(tester.element(choice), alignment: 0.5);
  await tester.tap(choice);
  await tester.pump();
  _tapProfileCaptureDone(tester);
}

Future<void> _cleanupProfileInlineSavePending(WidgetTester tester) async {
  _profileInlineSavePendingRepository.releaseHeldUpdate();
  await tester.pump();
}

/// A prompt answer saves when it loses focus, so the driver edits the
/// answer under the perfect-event prompt, then moves focus away. The failing
/// repository turns that save into the inline error.
Future<void> _driveProfileInlineSaveError(WidgetTester tester) async {
  final card = find.ancestor(
    of: find.text(_profilePerfectRunPromptTitle),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'profile-prompt-card-',
          ),
    ),
  );
  await tester.dragUntilVisible(
    card,
    find.byKey(const ValueKey('profile-edit-screen')),
    const Offset(0, -300),
  );
  await tester.ensureVisible(card);
  await tester.pump();
  final answer = find.descendant(
    of: card.first,
    matching: find.byType(EditableText),
  );
  expect(answer, findsOneWidget);
  await tester.tap(answer);
  await tester.pump();
  await tester.enterText(answer, 'A sunrise loop that ends with idli.');
  await tester.pump();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.pump();
}

Future<void> _openProfileCaptureField(WidgetTester tester, String label) async {
  final field = _profileCaptureInfoTile(label);
  await tester.dragUntilVisible(
    field,
    find.byKey(const ValueKey('profile-edit-screen')),
    const Offset(0, -300),
  );
  // To the middle, clear of the top bar that floats over the page.
  await Scrollable.ensureVisible(tester.element(field), alignment: 0.5);
  await tester.pump();
  await tester.tap(field);
  await tester.pump();
}

Finder _profileCaptureInfoTile(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is CatchField &&
      widget.title == label &&
      widget.variant == CatchFieldVariant.row,
);

Finder _profileCaptureChip(String label) =>
    find.widgetWithText(CatchChip, label);

void _tapProfileCaptureDone(WidgetTester tester) {
  final doneButton = find.widgetWithText(CatchButton, 'Done');
  tester.widget<CatchButton>(doneButton).onPressed?.call();
}

class _CaptureFailingImageUploadRepository extends Fake
    implements ImageUploadRepository {
  @override
  Future<XFile?> pickImage({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
  }) async {
    return XFile.fromData(
      _createOrganizerPngBytes(),
      name: 'profile-upload-failure.png',
      mimeType: 'image/png',
    );
  }

  @override
  Future<UploadedImage> uploadUserProfilePhoto({
    required String uid,
    required int index,
    required XFile image,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    throw obviousOfflineException(
      context: const BackendErrorContext(
        service: BackendService.storage,
        action: 'upload profile photo',
        resource: 'profile_photos',
      ),
    );
  }
}

List<Object> _publicProfileProviderOverrides({
  String uid = ProfileSurfaceFixtures.targetUid,
  PublicProfile? profile,
  Stream<PublicProfile?>? profileStream,
}) {
  final effectiveProfile =
      profile ??
      (uid == ProfileSurfaceFixtures.ownUid
          ? _profileCaptureOwnNoNetwork
          : _profileCaptureTargetNoNetwork);
  return [
    uidProvider.overrideWithValue(
      const AsyncData<String?>(ProfileSurfaceFixtures.viewerUid),
    ),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream<UserProfile?>.value(ProfileSurfaceFixtures.viewer),
    ),
    watchPublicProfileProvider(uid).overrideWith(
      (ref) => profileStream ?? Stream<PublicProfile?>.value(effectiveProfile),
    ),
    publicProfileRepositoryProvider.overrideWithValue(
      ProfileFixturePublicProfileRepository({
        uid: effectiveProfile,
        ProfileSurfaceFixtures.targetUid: _profileCaptureTargetNoNetwork,
        ProfileSurfaceFixtures.ownUid: _profileCaptureOwnNoNetwork,
      }),
    ),
    safetyRepositoryProvider.overrideWithValue(
      const ProfileFixtureSafetyRepository(),
    ),
  ];
}

Widget _selfProfileCapture() => const ProfileScreen();

Widget _selfProfileEditCapture() => const ProfileEditScreen();

class _SelfProfileUploadFailureCapture extends ConsumerStatefulWidget {
  const _SelfProfileUploadFailureCapture();

  @override
  ConsumerState<_SelfProfileUploadFailureCapture> createState() =>
      _SelfProfileUploadFailureCaptureState();
}

class _SelfProfileUploadFailureCaptureState
    extends ConsumerState<_SelfProfileUploadFailureCapture> {
  var _seeded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _seedFailure());
  }

  void _seedFailure() {
    if (!mounted || _seeded) return;
    _seeded = true;
    PhotoUploadController.uploadPhotoMutation.reset(ref);
    unawaited(
      PhotoUploadController.uploadPhotoMutation
          .run(ref, (tx) async {
            await tx
                .get(photoUploadControllerProvider.notifier)
                .savePhoto(index: 1, imageBytes: Uint8List(1));
          })
          .catchError((_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => _selfProfileEditCapture();
}

Widget _publicProfileCapture({
  String uid = ProfileSurfaceFixtures.targetUid,
  PublicProfile? initialProfile,
}) => _poppableRouteCapture(
  PublicProfileScreen(
    uid: uid,
    initialProfile: initialProfile,
    onEditOwn: () {},
  ),
);

Widget _poppableRouteCapture(Widget child) {
  PageRoute<void> routeFor(Widget routeChild) {
    return PageRouteBuilder<void>(
      pageBuilder: (context, animation, secondaryAnimation) => routeChild,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  return Navigator(
    onGenerateInitialRoutes: (navigator, initialRoute) => [
      routeFor(const SizedBox.shrink()),
      routeFor(child),
    ],
  );
}

class _PublicProfileReportMutationCapture extends ConsumerStatefulWidget {
  const _PublicProfileReportMutationCapture({required this.mode});

  final _PublicProfileReportMutationMode mode;

  @override
  ConsumerState<_PublicProfileReportMutationCapture> createState() =>
      _PublicProfileReportMutationCaptureState();
}

class _PublicProfileReportMutationCaptureState
    extends ConsumerState<_PublicProfileReportMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      PublicProfileController.reportUserMutation.reset(ref);
      PublicProfileController.blockUserMutation.reset(ref);
      switch (widget.mode) {
        case _PublicProfileReportMutationMode.blockPending:
          _runPending(PublicProfileController.blockUserMutation);
          break;
        case _PublicProfileReportMutationMode.pending:
          _runPending(PublicProfileController.reportUserMutation);
          break;
        case _PublicProfileReportMutationMode.success:
          _runSuccess(PublicProfileController.reportUserMutation);
          break;
      }
    });
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    _publicProfileReportPendingCompleter = completer;
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runSuccess(Mutation<void> mutation) {
    unawaited(
      mutation.run(ref, (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }),
    );
  }

  @override
  Widget build(BuildContext context) => _publicProfileCapture();
}

enum _PublicProfileReportMutationMode { pending, blockPending, success }

Completer<void>? _publicProfileReportPendingCompleter;

Future<void> _cleanupPublicProfileReportPending(WidgetTester tester) async {
  final completer = _publicProfileReportPendingCompleter;
  _publicProfileReportPendingCompleter = null;
  if (completer != null && !completer.isCompleted) {
    completer.complete();
  }
}

class _PublicProfileReportSheetCapture extends StatelessWidget {
  const _PublicProfileReportSheetCapture();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: PersonReportSheet(
        name: ProfileSurfaceFixtures.targetPublicProfile.name,
        onSend: (_) async => throw StateError('Capture report failed'),
      ),
    );
  }
}

class _PublicProfileBlockDialogCapture extends StatefulWidget {
  const _PublicProfileBlockDialogCapture();

  @override
  State<_PublicProfileBlockDialogCapture> createState() =>
      _PublicProfileBlockDialogCaptureState();
}

class _PublicProfileBlockDialogCaptureState
    extends State<_PublicProfileBlockDialogCapture> {
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        showBlockUserDialog(
          context: context,
          name: ProfileSurfaceFixtures.targetPublicProfile.name,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

NetworkException _dashboardOfflineException({required String action}) {
  return obviousOfflineException(
    context: BackendErrorContext(
      service: BackendService.firestore,
      action: action,
      resource: 'dashboard',
    ),
  );
}

List<Object> _dashboardProviderOverrides({
  Stream<UserProfile?>? profileStream,
  Stream<List<OrganizerFollow>>? membershipsStream,
  Stream<List<Event>>? signedUpEventsStream,
  List<OrganizerFollow>? memberships,
  List<Event>? signedUpEvents,
  AsyncValue<List<Event>>? attendedEvents,
  AsyncValue<List<ActivityNotification>>? notifications,
  AsyncValue<WeeklyActivitySnapshot>? weeklyActivity,
  AsyncValue<List<Review>>? reviews,
  AsyncValue<List<ExploreEventRecommendationCandidate>>? recommendations,
  AsyncValue<List<Event>>? nearYou,
}) {
  final nearYouQuery = dashboardNearYouQuery(captureViewer, _captureNow);
  final effectiveMemberships =
      memberships ??
      [
        _captureMembership(
          organizerId: _dashboardJoinedOrganizer.id,
          uid: captureViewerUid,
        ),
      ];
  final effectiveSignedUpEvents = signedUpEvents ?? _dashboardSignedUpEvents;
  final followedOrganizerIds = effectiveMemberships
      .map((membership) => membership.organizerId)
      .toList(growable: false);
  final recommendationsQuery = ExploreRecommendationsQuery(
    userId: captureViewerUid,
    followedOrganizerIds: followedOrganizerIds,
  );

  return [
    dashboardNowProvider.overrideWithValue(_captureNow),
    uidProvider.overrideWith((ref) => Stream.value(captureViewerUid)),
    watchUserProfileProvider.overrideWith(
      (ref) => profileStream ?? Stream.value(captureViewer),
    ),
    watchActiveOrganizerFollowsForUserProvider(captureViewerUid).overrideWith(
      (ref) =>
          membershipsStream ??
          Stream<List<OrganizerFollow>>.value(effectiveMemberships),
    ),
    watchSignedUpEventCardsProvider(captureViewerUid).overrideWith(
      (ref) =>
          (signedUpEventsStream ??
                  Stream<List<Event>>.value(effectiveSignedUpEvents))
              .map(guestEventCardsOf),
    ),
    watchAttendedEventCardsProvider(captureViewerUid).overrideWithValue(
      _captureCardsAsync(attendedEvents ?? AsyncData(_dashboardAttendedEvents)),
    ),
    watchActivityNotificationsProvider(
      captureViewerUid,
    ).overrideWithValue(notifications ?? AsyncData(_dashboardNotifications)),
    organizersRepositoryProvider.overrideWith(
      (ref) => _captureOrganizersRepository,
    ),
    watchOrganizersHostedByProvider(
      captureViewerUid,
    ).overrideWithValue(AsyncData([_dashboardHostOrganizer])),
    watchOrganizersOwnedByProvider(
      captureViewerUid,
    ).overrideWithValue(const AsyncData([])),
    watchEventsForOrganizerProvider(
      _dashboardHostOrganizer.id,
    ).overrideWithValue(AsyncData([_dashboardHostEvent])),
    // The provider is deprecated in the root package; captures still pin it
    // so a screen that reads it renders the same frame.
    // ignore: deprecated_member_use
    weeklyActivityProvider.overrideWithValue(
      weeklyActivity ??
          AsyncData(
            WeeklyActivitySnapshot.permissionRequired(
              referenceDate: _captureNow,
              platformLabel: 'Apple Health',
            ),
          ),
    ),
    watchReviewsByUserProvider(
      captureViewerUid,
    ).overrideWithValue(reviews ?? const AsyncData<List<Review>>([])),
    if (nearYouQuery != null)
      discoverableEventsProvider(nearYouQuery).overrideWith(
        (ref) async => switch (nearYou) {
          AsyncData(:final value) => value,
          AsyncError(:final error) => throw error,
          null => _dashboardNearYouEvents,
          _ => Completer<List<Event>>().future,
        },
      ),
    exploreRecommendedEventsProvider(recommendationsQuery).overrideWithValue(
      recommendations ??
          AsyncData([
            ExploreEventRecommendationCandidate(
              event: _dashboardRecommendedEvent,
              organizerName: memberDiscoveryOrganizers[2].name,
              organizerLocation: memberDiscoveryOrganizers[2].location,
            ),
          ]),
    ),
  ];
}

enum _DashboardCheckInMutationMode { pending, error }

/// Until the screen has loaded and follows what a capture is about to run. An
/// action nothing follows yet leaves no trace on the screen.
Future<void> _untilFollowed() =>
    Future<void>.delayed(const Duration(milliseconds: 200));

class _DashboardCheckInMutationCapture extends ConsumerStatefulWidget {
  const _DashboardCheckInMutationCapture({required this.mode});

  final _DashboardCheckInMutationMode mode;

  @override
  ConsumerState<_DashboardCheckInMutationCapture> createState() =>
      _DashboardCheckInMutationCaptureState();
}

class _DashboardCheckInMutationCaptureState
    extends ConsumerState<_DashboardCheckInMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _untilFollowed();
      if (!mounted || _started) return;
      _started = true;
      EventBookingController.selfCheckInMutation.reset(ref);
      switch (widget.mode) {
        case _DashboardCheckInMutationMode.pending:
          _runPending(EventBookingController.selfCheckInMutation);
          break;
        case _DashboardCheckInMutationMode.error:
          _runError(EventBookingController.selfCheckInMutation);
          break;
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation) {
    unawaited(
      mutation
          .run(ref, (_) async => throw StateError('Capture check-in failed'))
          .catchError((_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => const DashboardScreen();
}

final _captureOrganizersRepository = organizer_test.FakeOrganizersRepository()
  ..organizersById[_dashboardJoinedOrganizer.id] = _dashboardJoinedOrganizer
  ..organizersById[_dashboardHostOrganizer.id] = _dashboardHostOrganizer
  ..organizersById[memberDiscoveryOrganizers[0].id] =
      memberDiscoveryOrganizers[0]
  ..organizersById[memberDiscoveryOrganizers[1].id] =
      memberDiscoveryOrganizers[1]
  ..organizersById[memberDiscoveryOrganizers[2].id] =
      memberDiscoveryOrganizers[2];

List<Object> _calendarProviderOverrides({
  AsyncValue<String?> uid = const AsyncData<String?>(captureViewerUid),
  AsyncValue<List<Event>>? signedUpEvents,
  AsyncValue<List<Event>>? savedEvents,
  AsyncValue<Map<String, String>>? organizerNames,
}) {
  final effectiveSignedUpEvents =
      signedUpEvents ?? AsyncData<List<Event>>(_dashboardSignedUpEvents);
  final effectiveSavedEvents =
      savedEvents ?? AsyncData<List<Event>>(_dashboardSavedEvents);
  final organizerNameQuery = OrganizerNameLookupQuery([
    for (final event in _asyncDataList(effectiveSignedUpEvents))
      event.organizerId,
    for (final event in _asyncDataList(effectiveSavedEvents)) event.organizerId,
  ]);

  return <Object>[
    uidProvider.overrideWithValue(uid),
    watchSignedUpEventCardsProvider(
      captureViewerUid,
    ).overrideWithValue(_captureCardsAsync(effectiveSignedUpEvents)),
    watchSavedEventCardsProvider(
      captureViewerUid,
    ).overrideWithValue(_captureCardsAsync(effectiveSavedEvents)),
    organizersRepositoryProvider.overrideWith(
      (ref) => _captureOrganizersRepository,
    ),
    if (organizerNames != null)
      organizerNameLookupProvider(
        organizerNameQuery,
      ).overrideWithValue(organizerNames),
  ];
}

List<T> _asyncDataList<T>(AsyncValue<List<T>> value) {
  return switch (value) {
    AsyncData<List<T>>(:final value) => value,
    _ => <T>[],
  };
}

List<Object> _savedEventsProviderOverrides({
  AsyncValue<String?> uid = const AsyncData<String?>(captureViewerUid),
  AsyncValue<List<Event>>? savedEvents,
  AsyncValue<Map<String, String>>? organizerNames,
}) {
  final effectiveSavedEvents =
      savedEvents ?? AsyncData<List<Event>>(_dashboardSavedEvents);
  final events = _asyncDataList(effectiveSavedEvents);
  final organizerNameQuery = OrganizerNameLookupQuery(
    events.map((event) => event.organizerId),
  );

  return <Object>[
    uidProvider.overrideWithValue(uid),
    watchSavedEventCardsProvider(
      captureViewerUid,
    ).overrideWithValue(_captureCardsAsync(effectiveSavedEvents)),
    organizersRepositoryProvider.overrideWith(
      (ref) => _captureOrganizersRepository,
    ),
    if (events.isNotEmpty)
      organizerNameLookupProvider(organizerNameQuery).overrideWithValue(
        organizerNames ??
            AsyncData<Map<String, String>>(_organizerNamesForEvents(events)),
      ),
  ];
}

Map<String, String> _organizerNamesForEvents(List<Event> events) {
  return <String, String>{
    for (final event in events)
      event.organizerId:
          _captureOrganizersRepository
              .organizersById[event.organizerId]
              ?.name ??
          event.organizerId,
  };
}

final _organizerDetailOrganizer = captureFixtures.captureOrganizer(
  id: 'club-detail-member',
  name: 'Sea Face Social',
  description:
      'A member-led running club for low-pressure miles, good coffee, and people who remember your name.',
  area: 'Bandra',
  hostName: 'Mira',
  tags: const ['running', 'coffee', 'members only'],
  memberCount: 214,
  rating: 4.9,
  reviewCount: 58,
  nextEventAt: DateTime(2026, 6, 2, 6, 45),
  nextEventLabel: 'Tue 6:45 AM',
);

final _organizerDetailEvents = [
  captureFixtures.captureEvent(
    id: 'event-club-detail-sunrise',
    organizer: _organizerDetailOrganizer,
    startTime: DateTime(2026, 6, 2, 6, 45),
    meetingPoint: 'Bandstand promenade',
    distanceKm: 6,
    bookedCount: 16,
    capacityLimit: 22,
    description: 'Morning miles with regroup points and a cafe finish.',
  ),
  captureFixtures.captureEvent(
    id: 'event-club-detail-weekend',
    organizer: _organizerDetailOrganizer,
    startTime: DateTime(2026, 6, 7, 8),
    meetingPoint: 'Bandra Fort gate',
    activityKind: ActivityKind.walking,
    distanceKm: 3,
    bookedCount: 19,
    capacityLimit: 28,
    description: 'A social weekend walk for new members.',
  ),
];

final _organizerDetailReviews = [
  buildReview(
    id: 'review-club-detail-1',
    organizerId: _organizerDetailOrganizer.id,
    reviewerUserId: 'runner-neha',
    reviewerName: 'Neha',
    comment: 'Friendly hosts, clear routes, and zero awkward hovering.',
    createdAt: DateTime(2026, 5, 24),
  ),
];

const _organizerPagePhotoImages = [
  AssetImage('assets/fixtures/event_social_run.jpg'),
  AssetImage('assets/fixtures/event_rooftop_social.jpg'),
  AssetImage('assets/fixtures/event_dinner_table.jpg'),
];

/// The organizer page in the states the page is designed for: with photos,
/// without any, between plans, just joined, and not claimed yet.
OrganizerPage _organizerPageSample({
  bool photos = true,
  bool events = true,
  bool reviews = true,
  bool claimed = true,
}) {
  PageEvent event(
    String id,
    String title,
    DateTime start,
    String place, {
    String price = 'Free',
    int? spotsLeft,
    int? cameCount,
    ActivityKind kind = ActivityKind.socialRun,
  }) => PageEvent(
    eventId: id,
    path: '/events/$id/',
    title: title,
    activityKind: kind,
    startTime: start,
    endTime: start.add(const Duration(hours: 2)),
    timezone: 'Asia/Kolkata',
    place: place,
    priceLabel: price,
    spotsLeft: spotsLeft,
    cameCount: cameCount,
  );
  PageReview review(
    String id,
    String name,
    int rating,
    String comment,
    DateTime at, {
    bool verified = true,
    PageReviewReply? reply,
  }) => PageReview(
    id: id,
    reviewerName: name,
    rating: rating,
    comment: comment,
    createdAt: at,
    verified: verified,
    reply: reply,
  );
  return OrganizerPage(
    organizerId: _organizerDetailOrganizer.id,
    path: '/organizers/${_organizerDetailOrganizer.id}/',
    name: 'Sea Face Social',
    description:
        'A member-led running club for low-pressure miles, good coffee, and people who remember your name. We regroup at every turn, so nobody runs alone.',
    city: 'Mumbai',
    area: 'Bandra West',
    instagramHandle: 'seafacesocial.example',
    mainActivity: ActivityKind.socialRun,
    verified: claimed,
    claim: claimed ? OrganizerPageClaim.verified : OrganizerPageClaim.unclaimed,
    claimable: !claimed,
    category: 'Run club',
    headline: claimed
        ? 'Low-pressure miles along the sea face, Tuesdays and Sundays. Coffee after, always.'
        : 'Weekly social runs and a monthly walk along the sea face.',
    facts: [
      const OrganizerPageFact(
        label: 'Where we meet',
        value: 'Bandstand promenade, Bandra West',
      ),
      if (claimed)
        const OrganizerPageFact(
          label: 'Who it suits',
          value: 'First-timers to regulars. Come on your own, most people do.',
        ),
    ],
    links: [
      if (claimed) ...[
        OrganizerPageLink(
          id: 'community',
          label: 'Join the WhatsApp community',
          url: Uri.parse('https://chat.whatsapp.com/example'),
          role: OrganizerPageLinkRole.community,
          pinned: true,
        ),
        OrganizerPageLink(
          id: 'strava',
          label: 'Strava club',
          subtitle: 'Every run, logged',
          url: Uri.parse('https://www.strava.com/clubs/example'),
          role: OrganizerPageLinkRole.route,
        ),
      ],
    ],
    pastEvents: [
      if (claimed && (events || reviews))
        for (var week = 1; week <= OrganizerPage.pastEventLimit; week++)
          event(
            'org-past-$week',
            'Sunday Run',
            DateTime.utc(2026, 5, 31, 1).subtract(Duration(days: 7 * week)),
            'Bandstand promenade',
            cameCount: 24,
          ),
    ],
    photos: [
      if (photos)
        for (final image in _organizerPagePhotoImages)
          OrganizerPagePhoto(url: image.assetName),
    ],
    formats: const ['Social runs', 'Coffee after', 'Beginners welcome'],
    upcomingEvents: [
      if (events) ...[
        event(
          'org-1',
          'Tuesday Sunrise Run',
          DateTime.utc(2026, 6, 2, 1, 15),
          'Bandstand promenade',
          spotsLeft: 6,
        ),
        event(
          'org-2',
          'Sunday Walk and Coffee',
          DateTime.utc(2026, 6, 7, 2, 30),
          'Bandra Fort gate',
          spotsLeft: 9,
          kind: ActivityKind.walking,
        ),
        event(
          'org-3',
          'Run Club Supper',
          DateTime.utc(2026, 6, 13, 14),
          'Pali Village',
          price: '₹899',
          spotsLeft: 0,
          kind: ActivityKind.dinner,
        ),
      ],
    ],
    reviewSummary: reviews
        ? const OrganizerPageReviewSummary(
            rating: 4.9,
            verifiedCount: 58,
            count: 61,
          )
        : const OrganizerPageReviewSummary(),
    latestReviews: [
      if (reviews) ...[
        review(
          'org-r1',
          'Neha',
          5,
          'Friendly hosts, clear routes, and zero awkward hovering.',
          DateTime(2026, 5, 24),
          reply: PageReviewReply(
            hostName: 'Mira',
            message: 'See you Sunday, Neha.',
            updatedAt: DateTime(2026, 5, 25),
          ),
        ),
        review(
          'org-r2',
          'Arjun',
          5,
          'Came alone, left with a pace group and a coffee plan.',
          DateTime(2026, 5, 10),
        ),
        review(
          'org-r3',
          'Tara',
          4,
          'Lovely crowd. The first mile is quicker than you expect.',
          DateTime(2026, 4, 26),
          verified: false,
        ),
      ],
    ],
    followerCount: claimed ? 214 : 3,
  );
}

ScreenCaptureEntry _organizerPageCapture({
  required String id,
  bool photos = true,
  bool events = true,
  bool reviews = true,
  bool claimed = true,
  bool follows = false,
  double? textScale,
  CaptureDevice device = CaptureDevice.reviewTall,
}) {
  final page = _organizerPageSample(
    photos: photos,
    events: events,
    reviews: reviews,
    claimed: claimed,
  );
  return ScreenCaptureEntry(
    id: id,
    routeIds: const <String>['organizerDetailScreen'],
    device: device,
    textScale: textScale ?? 1,
    precache: _organizerPagePhotoImages,
    providerOverrides: _organizerDetailProviderOverrides(
      membership: follows
          ? _captureMembership(
              organizerId: _organizerDetailOrganizer.id,
              uid: captureViewerUid,
            )
          : null,
      viewModel: AsyncData(
        OrganizerDetailViewModel(
          page: page,
          organizer: claimed ? _organizerDetailOrganizer : null,
          isHost: false,
          isMember: follows,
          upcomingEvents: page.upcomingEvents,
          userProfile: captureViewer,
          uid: captureViewerUid,
          isAuthenticated: true,
        ),
      ),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  );
}

OrganizerDetailViewModel _organizerDetailViewModel({
  Organizer? organizer,
  String? uid = captureViewerUid,
  bool isHost = false,
  bool isMember = true,
  bool isAuthenticated = true,
  List<Event>? upcomingEvents,
  List<Review>? reviews,
  UserProfile? userProfile,
  bool includeUserProfile = true,
}) {
  final page = buildOrganizerPage(
    organizer ?? _organizerDetailOrganizer,
    events: upcomingEvents ?? _organizerDetailEvents,
    reviews: reviews ?? _organizerDetailReviews,
  );
  return OrganizerDetailViewModel(
    page: page,
    organizer: organizer ?? _organizerDetailOrganizer,
    isHost: isHost,
    isMember: isMember,
    upcomingEvents: page.upcomingEvents,
    userProfile: includeUserProfile ? userProfile ?? captureViewer : null,
    uid: uid,
    isAuthenticated: isAuthenticated,
  );
}

List<Object> _organizerDetailProviderOverrides({
  String? uid = captureViewerUid,
  OrganizerFollow? membership,
  required AsyncValue<OrganizerDetailViewModel?> viewModel,
}) {
  final effectiveUid = uid;
  return [
    uidProvider.overrideWith((ref) => Stream.value(effectiveUid)),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream.value(effectiveUid == null ? null : captureViewer),
    ),
    if (effectiveUid != null)
      watchOrganizerFollowProvider(
        _organizerDetailOrganizer.id,
        effectiveUid,
      ).overrideWith((ref) => Stream.value(membership)),
    organizerDetailViewModelProvider(
      _organizerDetailOrganizer.id,
    ).overrideWith((ref) => viewModel),
  ];
}

Widget _organizerDetailScreenCapture({bool includeInitialOrganizer = true}) {
  return OrganizerDetailScreen(
    organizerId: _organizerDetailOrganizer.id,
    initialOrganizer: includeInitialOrganizer
        ? _organizerDetailOrganizer
        : null,
  );
}

/// An organizer nobody follows yet, and what the server makes of a follow in
/// [repository].
List<Object> _organizerDetailFollowOverrides(
  organizer_test.FakeOrganizersRepository repository,
) => <Object>[
  ..._organizerDetailProviderOverrides(
    viewModel: AsyncData(_organizerDetailViewModel(isMember: false)),
  ),
  organizersRepositoryProvider.overrideWithValue(repository),
  errorLoggerProvider.overrideWithValue(CaptureSilentErrorLogger()),
];

Future<void> _pressFollow(WidgetTester tester) async {
  final follow = find.widgetWithText(CatchButton, 'Follow');
  // Scrolls only when the button is below the window, so the cover stays.
  await Scrollable.ensureVisible(
    tester.element(follow),
    alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
  );
  await tester.pump();
  await tester.tap(follow);
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
}

/// Never answers a follow, so it stays under way.
class _HeldFollowRepository extends organizer_test.FakeOrganizersRepository {
  @override
  Future<void> joinOrganizer(String organizerId) => Completer<void>().future;
}

Uint8List _createOrganizerPngBytes() {
  return base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAwAAAAMCAYAAABWdVznAAAAFkl'
    'EQVR42mO4Y+DwnxTMMKphVAN2DAApmUpA0AfJaAAAAABJRU5ErkJggg==',
  );
}

List<Object> _hostOrganizerDetailProviderOverrides({
  String? uid = HostOperationsFixtures.hostUid,
  Organizer? organizer,
  OrganizerFollow? membership,
  AsyncValue<OrganizerDetailViewModel?>? viewModel,
}) {
  final effectiveOrganizer =
      organizer ?? _hostOrganizerDetailReferenceOrganizer;
  return [
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream.value(uid == null ? null : HostOperationsFixtures.owner),
    ),
    if (uid != null)
      watchOrganizerFollowProvider(
        effectiveOrganizer.id,
        uid,
      ).overrideWith((ref) => Stream<OrganizerFollow?>.value(membership)),
    organizerDetailViewModelProvider(effectiveOrganizer.id).overrideWith(
      (ref) =>
          viewModel ??
          AsyncData<OrganizerDetailViewModel?>(
            _hostOrganizerDetailViewModel(
              organizer: effectiveOrganizer,
              uid: uid,
            ),
          ),
    ),
  ];
}

OrganizerDetailViewModel _hostOrganizerDetailViewModel({
  Organizer? organizer,
  String? uid = HostOperationsFixtures.hostUid,
  bool? isHost,
  List<Event>? upcomingEvents,
  List<Review> reviews = const <Review>[],
}) {
  final effectiveOrganizer =
      organizer ?? _hostOrganizerDetailReferenceOrganizer;
  final defaultEvents =
      effectiveOrganizer.id == _hostOrganizerDetailReferenceOrganizer.id
      ? _hostOrganizerDetailReferenceEvents
      : HostOperationsFixtures.eventsByOrganizer[effectiveOrganizer.id] ??
            const <Event>[];
  final page = buildOrganizerPage(
    effectiveOrganizer,
    events: upcomingEvents ?? defaultEvents,
    reviews: reviews,
  );
  return OrganizerDetailViewModel(
    page: page,
    organizer: effectiveOrganizer,
    isHost: isHost ?? (uid != null && effectiveOrganizer.isHostedBy(uid)),
    isMember: false,
    upcomingEvents: page.upcomingEvents,
    userProfile: uid == null ? null : HostOperationsFixtures.owner,
    uid: uid,
    isAuthenticated: uid != null,
  );
}

EventSuccessAssignment _hostManageAssignment({
  required Event event,
  required String uid,
  required String label,
  required String title,
  required List<String> peerUids,
  required DateTime now,
  String source = 'capture_fixture',
}) {
  return EventSuccessAssignment(
    id: eventSuccessAssignmentId(
      eventId: event.id,
      moduleId: EventSuccessModuleCatalog.microPods.id,
      uid: uid,
    ),
    eventId: event.id,
    organizerId: event.organizerId,
    uid: uid,
    moduleId: EventSuccessModuleCatalog.microPods.id,
    label: label,
    displayTitle: title,
    displaySubtitle: 'Start here, then follow the host cue.',
    peerUids: peerUids,
    unitKind: 'pods',
    unitLabel: label,
    source: source,
    createdAt: now.subtract(const Duration(minutes: 12)),
    updatedAt: now,
  );
}

final _hostInquiryMatch = MatchesChatSurfaceFixtures.hostInquiryMatches.first;

final _hostInquiryMessages = <ChatMessage>[
  MatchesChatSurfaceFixtures.message(
    id: 'host-inquiry-message-1',
    senderId: MatchesChatSurfaceFixtures.guestUid,
    text: 'Is there parking near the start?',
    sentAt: MatchesChatSurfaceFixtures.now.subtract(
      const Duration(minutes: 18),
    ),
  ),
  MatchesChatSurfaceFixtures.message(
    id: 'host-inquiry-message-2',
    senderId: MatchesChatSurfaceFixtures.hostUid,
    text: 'Yes. Park near the jetty and meet us by the sea-facing steps.',
    sentAt: MatchesChatSurfaceFixtures.now.subtract(
      const Duration(minutes: 12),
    ),
  ),
];

final _hostInquiryImageDayMessages = <ChatMessage>[
  MatchesChatSurfaceFixtures.message(
    id: 'host-inquiry-yesterday-1',
    senderId: MatchesChatSurfaceFixtures.guestUid,
    text: 'Sharing this before I book - is the route beginner friendly?',
    sentAt: MatchesChatSurfaceFixtures.now.subtract(const Duration(days: 1)),
  ),
  MatchesChatSurfaceFixtures.message(
    id: 'host-inquiry-yesterday-2',
    senderId: MatchesChatSurfaceFixtures.hostUid,
    text: 'Yes. We keep it conversational and regroup at each turn.',
    sentAt: MatchesChatSurfaceFixtures.now
        .subtract(const Duration(days: 1))
        .add(const Duration(minutes: 8)),
  ),
  MatchesChatSurfaceFixtures.message(
    id: 'host-inquiry-image-1',
    senderId: MatchesChatSurfaceFixtures.hostUid,
    text: 'This is the meeting landmark at the jetty.',
    imageUrl: _organizerHeroPortraitAssetPath,
    sentAt: MatchesChatSurfaceFixtures.now.subtract(
      const Duration(minutes: 34),
    ),
  ),
  MatchesChatSurfaceFixtures.message(
    id: 'host-inquiry-today-1',
    senderId: MatchesChatSurfaceFixtures.guestUid,
    text: 'Perfect. I will arrive ten minutes early for check-in.',
    sentAt: MatchesChatSurfaceFixtures.now.subtract(
      const Duration(minutes: 18),
    ),
  ),
];

List<Object> _hostChatProviderOverrides({
  String? uid = MatchesChatSurfaceFixtures.hostUid,
  Match? match,
  String? matchId,
  List<ChatMessage>? messages,
  bool matchLoading = false,
  Object? matchError,
  bool messagesLoading = false,
  Object? messagesError,
  bool includeEvent = true,
  bool includeOrganizer = true,
}) {
  final effectiveMatch = match ?? _hostInquiryMatch;
  final id = matchId ?? effectiveMatch.id;
  final hasMatch = matchId == null || match != null;
  final effectiveMessages =
      messages ?? (hasMatch ? _hostInquiryMessages : const <ChatMessage>[]);
  final matchRepository = MatchesChatFixtureMatchRepository(
    matches: [if (hasMatch) effectiveMatch],
    matchById: {id: hasMatch ? effectiveMatch : null},
    matchError: matchError,
  );
  final conversationRepository = MatchesChatFixtureConversationRepository(
    messagesByConversationId: {id: effectiveMessages},
    loading: messagesLoading,
    messagesError: messagesError,
    failSends: true,
  );
  final effectiveEvent = includeEvent ? MatchesChatSurfaceFixtures.event : null;
  final effectiveOrganizer = includeOrganizer
      ? MatchesChatSurfaceFixtures.organizer
      : null;

  return [
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    matchRepositoryProvider.overrideWithValue(matchRepository),
    conversationRepositoryProvider.overrideWithValue(conversationRepository),
    safetyRepositoryProvider.overrideWithValue(
      const MatchesChatFixtureSafetyRepository(),
    ),
    externalShareControllerProvider.overrideWithValue(
      ExternalShareController((_) async {}),
    ),
    matchStreamProvider(id).overrideWith((ref) {
      if (matchLoading) return MatchesChatSurfaceFixtures.loadingStream();
      if (matchError != null) {
        return Stream<Match?>.error(matchError, StackTrace.empty);
      }
      return Stream<Match?>.value(hasMatch ? effectiveMatch : null);
    }),
    watchConversationMessagesProvider(id).overrideWith(
      (ref) => conversationRepository.watchMessages(conversationId: id),
    ),
    watchOrganizerProvider(
      MatchesChatSurfaceFixtures.organizer.id,
    ).overrideWith((ref) => Stream<Organizer?>.value(effectiveOrganizer)),
    watchEventProvider(
      MatchesChatSurfaceFixtures.event.id,
    ).overrideWith((ref) => Stream<Event?>.value(effectiveEvent)),
    for (final profile in MatchesChatSurfaceFixtures.profiles.values)
      watchPublicProfileProvider(
        profile.uid,
      ).overrideWith((ref) => Stream.value(profile)),
  ];
}

Widget _hostChatCapture({
  Match? match,
  String? matchId,
  String? initialDraftText,
}) {
  final effectiveMatch = match ?? _hostInquiryMatch;
  final id = matchId ?? effectiveMatch.id;
  return AppRoleCapture(
    role: AppRole.host,
    child: ChatScreen(matchId: id, initialDraftText: initialDraftText),
  );
}

Widget _hostChatKeyboardCapture() {
  return _HostChatKeyboardInset(
    child: _hostChatCapture(
      initialDraftText:
          'Thanks, Aarav. We will hold the check-in desk near the sea-facing '
          'steps, then move as a group once everyone has arrived.',
    ),
  );
}

class _HostChatKeyboardInset extends StatelessWidget {
  const _HostChatKeyboardInset({required this.child});

  static const _keyboardInset = EdgeInsets.only(bottom: 318);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(bottom: 0),
        viewInsets: _keyboardInset,
      ),
      child: child,
    );
  }
}

class _HostChatBlockDialogCapture extends StatefulWidget {
  const _HostChatBlockDialogCapture({required this.child});

  final Widget child;

  @override
  State<_HostChatBlockDialogCapture> createState() =>
      _HostChatBlockDialogCaptureState();
}

class _HostChatBlockDialogCaptureState
    extends State<_HostChatBlockDialogCapture> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shown) return;
      _shown = true;
      unawaited(showBlockUserDialog(context: context, name: 'Aarav'));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _HostChatSafetyPendingMenuCapture extends StatelessWidget {
  const _HostChatSafetyPendingMenuCapture();

  @override
  Widget build(BuildContext context) {
    return AppRoleCapture(
      role: AppRole.host,
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                CatchSpacing.screenPx,
                CatchSpacing.s3,
                CatchSpacing.screenPx,
                CatchSpacing.screenPb,
              ),
              child: CatchMenu<String>(
                width: CatchLayout.actionMenuWidth,
                items: [
                  CatchMenuItem<String>(
                    value: 'report',
                    label: 'Report',
                    sublabel: 'Submitting...',
                    icon: CatchIcons.flag,
                    enabled: false,
                  ),
                  CatchMenuItem<String>(
                    value: 'block',
                    label: 'Block',
                    sublabel: 'Blocking...',
                    icon: CatchIcons.block,
                    danger: true,
                    enabled: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final _matchesCaptureConsumerMatches =
    MatchesChatSurfaceFixtures.populatedMatches;

final _matchesCaptureDuplicateMatches = <Match>[
  MatchesChatSurfaceFixtures.activeConversationMatch(
    id: 'design-match-taylor-older',
    preview: 'Earlier thread from the same event.',
    lastMessageAt: MatchesChatSurfaceFixtures.now.subtract(
      const Duration(hours: 5),
    ),
  ),
  MatchesChatSurfaceFixtures.activeConversationMatch(
    id: 'design-match-taylor-latest',
    preview: 'This row should win after duplicate collapse.',
    lastMessageAt: MatchesChatSurfaceFixtures.now.subtract(
      const Duration(minutes: 14),
    ),
  ),
  MatchesChatSurfaceFixtures.newMatch(),
];

NetworkException _matchesOfflineException({required String action}) {
  return MatchesChatSurfaceFixtures.offlineException(action: action);
}

List<Object> _matchesListProviderOverrides({
  String? uid = MatchesChatSurfaceFixtures.viewerUid,
  AsyncValue<ChatsListViewModel>? viewModel,
  List<Match>? matches,
  Object? matchesError,
}) {
  final effectiveMatches = matches ?? _matchesCaptureConsumerMatches;
  final effectiveViewModel =
      viewModel ??
      AsyncData<ChatsListViewModel>(
        _matchesListViewModelFor(
          uid: uid ?? MatchesChatSurfaceFixtures.viewerUid,
          matches: effectiveMatches,
        ),
      );
  final matchRepository = MatchesChatFixtureMatchRepository(
    matches: effectiveMatches,
    matchesError: matchesError,
  );

  return [
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    chatsListViewModelProvider.overrideWithValue(effectiveViewModel),
    eventChatDirectoryProvider.overrideWith(
      (ref) => Stream.value(
        effectiveMatches.isEmpty
            ? const <EventChatAccess>[]
            : captureEventGroups,
      ),
    ),
    matchRepositoryProvider.overrideWithValue(matchRepository),
    if (uid != null)
      watchMatchesForUserProvider(uid).overrideWith((ref) {
        if (matchesError != null) {
          return Stream<List<Match>>.error(matchesError, StackTrace.empty);
        }
        return Stream<List<Match>>.value(effectiveMatches);
      }),
    watchEventProvider(MatchesChatSurfaceFixtures.eventId).overrideWith(
      (ref) => Stream<Event?>.value(MatchesChatSurfaceFixtures.event),
    ),
    watchOrganizerProvider(MatchesChatSurfaceFixtures.organizerId).overrideWith(
      (ref) => Stream<Organizer?>.value(MatchesChatSurfaceFixtures.organizer),
    ),
    ..._matchesPublicProfileOverrides,
  ];
}

ChatsListViewModel _matchesListViewModelFor({
  required String uid,
  required List<Match> matches,
  bool hostMode = false,
}) {
  final roleMatches = hostMode || AppConfig.appRole.isHost
      ? matches.where((match) => match.isOrganizerHostInquiry).toList()
      : matches;
  final collapsed = collapseMatchesByOtherUser(roleMatches, uid);
  final newMatches = <ChatThreadPreview>[];
  final conversations = <ChatThreadPreview>[];

  for (final match in collapsed) {
    final preview = _matchesThreadPreviewFor(match: match, uid: uid);
    if (preview.hasConversation) {
      conversations.add(preview);
    } else {
      newMatches.add(preview);
    }
  }

  newMatches.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  conversations.sort((a, b) => b.timestamp.compareTo(a.timestamp));

  return ChatsListViewModel(
    newMatches: List.unmodifiable(newMatches),
    conversations: List.unmodifiable(conversations),
    totalThreadCount: collapsed.length,
  );
}

ChatThreadPreview _matchesThreadPreviewFor({
  required Match match,
  required String uid,
}) {
  final otherUid = match.otherId(uid);
  final profile = MatchesChatSurfaceFixtures.profileFor(otherUid);
  OrganizerHostProfile? hostProfile;
  if (match.isOrganizerHostInquiry) {
    for (final host
        in MatchesChatSurfaceFixtures.organizer.displayHostProfiles) {
      if (host.uid == otherUid) {
        hostProfile = host;
        break;
      }
    }
  }

  final displayName = hostProfile?.displayName ?? profile.name;
  final hasConversation = match.lastMessagePreview != null;
  final previewText = !hasConversation
      ? match.isOrganizerHostInquiry
            ? 'Ask the host'
            : 'You picked each other'
      : match.lastMessageSenderId == uid
      ? 'You: ${match.lastMessagePreview}'
      : match.lastMessagePreview!;

  return ChatThreadPreview(
    match: match,
    matchId: match.id,
    otherUid: otherUid,
    displayName: displayName,
    photoUrl: hostProfile?.avatarUrl ?? profile.primaryPhotoThumbnailUrl,
    previewText: previewText,
    timestamp: match.lastMessageAt ?? match.createdAt,
    unreadCount: match.unreadConversationCountFor(uid),
    hasConversation: hasConversation,
    eventIds: match.eventIds,
  );
}

List<Object> get _matchesPublicProfileOverrides {
  const uids = [
    MatchesChatSurfaceFixtures.taylorUid,
    MatchesChatSurfaceFixtures.morganUid,
    MatchesChatSurfaceFixtures.guestUid,
    'design-chat-guest-2',
    'design-chat-isha',
  ];

  return [
    for (final uid in uids)
      watchPublicProfileProvider(uid).overrideWith(
        (ref) => Stream<PublicProfile?>.value(
          MatchesChatSurfaceFixtures.profileFor(uid),
        ),
      ),
  ];
}

Widget _matchesListCapture({
  String searchQuery = '',
  AppRole role = AppRole.consumer,
  Widget child = const ChatsListScreen(),
}) {
  return AppRoleCapture(
    role: role,
    child: _ChatSearchQuerySeed(query: searchQuery, child: child),
  );
}

class _ChatSearchQuerySeed extends ConsumerStatefulWidget {
  const _ChatSearchQuerySeed({required this.query, required this.child});

  final String query;
  final Widget child;

  @override
  ConsumerState<_ChatSearchQuerySeed> createState() =>
      _ChatSearchQuerySeedState();
}

class _ChatSearchQuerySeedState extends ConsumerState<_ChatSearchQuerySeed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(chatSearchQueryProvider.notifier).setQuery(widget.query);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _MatchCelebrationCapture extends StatelessWidget {
  const _MatchCelebrationCapture();

  @override
  Widget build(BuildContext context) {
    final match = MatchesChatSurfaceFixtures.activeConversationMatch();
    return MatchCelebrationDialog(
      otherUid: match.otherId(MatchesChatSurfaceFixtures.viewerUid),
      onSendMessage: () {},
      onKeepSwiping: () {},
    );
  }
}

List<Object> _matchChatProviderOverrides({
  String? uid = MatchesChatSurfaceFixtures.viewerUid,
  Match? match,
  String? matchId,
  List<ChatMessage>? messages,
  bool messagesLoading = false,
  Object? messagesError,
  Object? matchError,
  Event? event,
  bool includeEvent = true,
  Iterable<PublicProfile> publicProfiles = const <PublicProfile>[],
  SuvbotRepository suvbotRepository =
      const MatchesChatFixtureSuvbotRepository(),
}) {
  final effectiveMatch =
      match ?? MatchesChatSurfaceFixtures.activeConversationMatch();
  final id = matchId ?? effectiveMatch.id;
  final effectiveMessages =
      messages ??
      (matchId == null || match != null
          ? MatchesChatSurfaceFixtures.conversationMessages
          : const <ChatMessage>[]);
  final matchRepository = MatchesChatFixtureMatchRepository(
    matches: [if (matchId == null || match != null) effectiveMatch],
    matchById: {id: matchId == null || match != null ? effectiveMatch : null},
    matchError: matchError,
  );
  final conversationRepository = MatchesChatFixtureConversationRepository(
    messagesByConversationId: {id: effectiveMessages},
    loading: messagesLoading,
    messagesError: messagesError,
    failSends: true,
  );
  final effectiveEvent = includeEvent
      ? event ?? MatchesChatSurfaceFixtures.event
      : null;
  final effectiveEventId = effectiveMatch.eventIds.isEmpty
      ? MatchesChatSurfaceFixtures.eventId
      : effectiveMatch.eventIds.first;
  final effectiveOrganizerId =
      effectiveEvent?.organizerId ?? MatchesChatSurfaceFixtures.organizerId;

  return [
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    matchRepositoryProvider.overrideWithValue(matchRepository),
    conversationRepositoryProvider.overrideWithValue(conversationRepository),
    suvbotRepositoryProvider.overrideWithValue(suvbotRepository),
    safetyRepositoryProvider.overrideWithValue(
      const MatchesChatFixtureSafetyRepository(),
    ),
    externalShareControllerProvider.overrideWithValue(
      ExternalShareController((_) async {}),
    ),
    matchStreamProvider(id).overrideWith((ref) {
      if (matchError != null) {
        return Stream<Match?>.error(matchError, StackTrace.empty);
      }
      return Stream<Match?>.value(
        matchId == null || match != null ? effectiveMatch : null,
      );
    }),
    watchConversationMessagesProvider(id).overrideWith(
      (ref) => conversationRepository.watchMessages(conversationId: id),
    ),
    watchEventProvider(
      effectiveEventId,
    ).overrideWith((ref) => Stream<Event?>.value(effectiveEvent)),
    watchOrganizerProvider(effectiveOrganizerId).overrideWith(
      (ref) => Stream<Organizer?>.value(MatchesChatSurfaceFixtures.organizer),
    ),
    ..._matchesPublicProfileOverrides,
    for (final profile in publicProfiles)
      watchPublicProfileProvider(
        profile.uid,
      ).overrideWith((ref) => Stream<PublicProfile?>.value(profile)),
  ];
}

Widget _matchChatCapture({
  Match? match,
  String? matchId,
  PublicProfile? initialProfile,
  String? initialDraftText,
  AppRole role = AppRole.consumer,
  bool includeInitialProfile = true,
}) {
  final effectiveMatch =
      match ?? MatchesChatSurfaceFixtures.activeConversationMatch();
  final id = matchId ?? effectiveMatch.id;
  return AppRoleCapture(
    role: role,
    child: ChatScreen(
      matchId: id,
      initialDraftText: initialDraftText,
      otherProfile: !includeInitialProfile || role == AppRole.host
          ? null
          : initialProfile ??
                MatchesChatSurfaceFixtures.profileFor(
                  effectiveMatch.otherId(MatchesChatSurfaceFixtures.viewerUid),
                ),
    ),
  );
}

Widget _matchChatKeyboardCapture() {
  return _MatchChatKeyboardInset(
    child: _matchChatCapture(
      initialDraftText:
          'Gallery shortlist first, then coffee near Carter Road after the '
          'Thursday evening run if the weather holds.',
    ),
  );
}

class _MatchChatKeyboardInset extends StatelessWidget {
  const _MatchChatKeyboardInset({required this.child});

  static const _keyboardInset = EdgeInsets.only(bottom: 318);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(bottom: 0),
        viewInsets: _keyboardInset,
      ),
      child: child,
    );
  }
}

class _MatchChatFeedbackNoticeCapture extends StatelessWidget {
  const _MatchChatFeedbackNoticeCapture({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        _matchChatCapture(
          initialDraftText: 'Gallery shortlist first, then coffee after.',
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(CatchSpacing.s3),
              // The ink toast: night text on an ink spotlight.
              child: CatchSurface(
                block: CatchSurfaceBlock.spotlight,
                color: CatchSurfaceColor.ink,
                padding: CatchSurfacePadding.md,
                child: CatchText(message, variant: CatchTextVariant.titleRow),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MatchChatBlockDialogCapture extends StatefulWidget {
  const _MatchChatBlockDialogCapture({required this.child});

  final Widget child;

  @override
  State<_MatchChatBlockDialogCapture> createState() =>
      _MatchChatBlockDialogCaptureState();
}

class _MatchChatBlockDialogCaptureState
    extends State<_MatchChatBlockDialogCapture> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shown) return;
      _shown = true;
      unawaited(showBlockUserDialog(context: context, name: 'Taylor'));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ChatShareCardCapture extends StatelessWidget {
  const _ChatShareCardCapture();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: CatchExternalShareSheet(
            media: ChatShareCard(
              messages: MatchesChatSurfaceFixtures.conversationMessages,
              currentUid: MatchesChatSurfaceFixtures.viewerUid,
              event: MatchesChatSurfaceFixtures.event,
            ),
            share: ExternalShareController((_) async {}),
            fileName: 'catch-chat-card.png',
            buttonLabel: 'Share card',
            footnote: 'Names, photos, and timestamps are hidden.',
            subject: 'Catch chat card',
            text: 'Shared from Catch.',
          ),
        ),
      ),
    );
  }
}

class _ChatComposerStatesCapture extends StatefulWidget {
  const _ChatComposerStatesCapture({this.role = AppRole.consumer});

  final AppRole role;

  @override
  State<_ChatComposerStatesCapture> createState() =>
      _ChatComposerStatesCaptureState();
}

class _ChatComposerStatesCaptureState
    extends State<_ChatComposerStatesCapture> {
  late final TextEditingController _readyController;
  late final TextEditingController _sendingController;
  late final TextEditingController _imagePendingController;
  late final TextEditingController _disabledController;

  @override
  void initState() {
    super.initState();
    _readyController = TextEditingController(text: 'That last loop was fun.');
    _sendingController = TextEditingController(text: 'Sending this now...');
    _imagePendingController = TextEditingController(
      text: 'Uploading a photo...',
    );
    _disabledController = TextEditingController();
  }

  @override
  void dispose() {
    _readyController.dispose();
    _sendingController.dispose();
    _imagePendingController.dispose();
    _disabledController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppRoleCapture(
      role: widget.role,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              ChatInput(
                controller: _readyController,
                sending: false,
                onSend: () {},
                onSendImage: () {},
              ),
              const SizedBox(height: 12),
              ChatInput(
                controller: _sendingController,
                sending: true,
                onSend: () {},
                onSendImage: () {},
              ),
              const SizedBox(height: 12),
              ChatInput(
                controller: _imagePendingController,
                sending: false,
                sendingImage: true,
                onSend: () {},
                onSendImage: () {},
              ),
              const SizedBox(height: 12),
              ChatInput(
                controller: _disabledController,
                sending: false,
                disabledReason: 'This chat is closed.',
                onSend: null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _hostEvent = captureFixtures.hostDemoEvent(
  role: 'hostLiveConsole',
  organizer: _dashboardHostOrganizer,
);

final _hostOrganizerDetailReferenceOrganizer = HostOperationsFixtures
    .primaryOrganizer
    .copyWith(
      name: 'Sunday sea-face crew',
      description:
          'The standing Saturday run - an easy 5K along the Bandra seafront as the light goes gold, coffee and bun maska after. No medals, no Strava pressure. Just show up, move, linger.',
      location: 'in-mh-mumbai',
      locationCityId: 'in-mh-mumbai',
      locationMarketId: 'in-mh-mumbai',
      area: 'Bandra',
      imageUrl: _organizerHeroPortraitAssetPath,
      profileImageUrl: _organizerHeroPortraitAssetPath,
      organizerPhotos: [
        _hostOrganizerDetailPhoto('club-detail-run-1', 0),
        _hostOrganizerDetailPhoto('club-detail-run-2', 1),
        _hostOrganizerDetailPhoto('club-detail-run-3', 2),
      ],
      tags: const ['Beginners ok', 'Coffee after'],
      memberCount: 124,
      rating: 4.7,
      reviewCount: 23,
      createdAt: DateTime(2025, 1, 12),
      nextEventAt: DateTime(2025, 6, 14, 6, 30),
      nextEventLabel: 'Sat 6:30 AM',
      instagramHandle: '@sundayseaface',
      phoneNumber: '+91 98200 11223',
      email: 'hello@seafacecrew.in',
      hostProfiles: const [
        OrganizerHostProfile(
          uid: HostOperationsFixtures.hostUid,
          displayName: 'Priya Kapoor',
          avatarUrl: _organizerHeroPortraitAssetPath,
          role: OrganizerHostRole.owner,
        ),
        OrganizerHostProfile(
          uid: HostOperationsFixtures.coHostUid,
          displayName: 'Arjun Mehta',
        ),
        OrganizerHostProfile(uid: 'design-host-sana', displayName: 'Sana Iyer'),
      ],
      hostDefaults: const OrganizerHostDefaults(
        supportedActivityKinds: [ActivityKind.running, ActivityKind.walking],
      ),
    );

final _hostOrganizerDetailReferenceEvents = [
  _hostEvent.copyWith(
    id: 'host-club-detail-run-14',
    organizerId: _hostOrganizerDetailReferenceOrganizer.id,
    startTime: DateTime(2025, 6, 14, 6, 30),
    endTime: DateTime(2025, 6, 14, 8),
    meetingPoint: 'Carter Road jetty',
    meetingLocation: const EventMeetingLocation(
      name: 'Carter Road jetty',
      address: 'Carter Road, Bandra West',
      latitude: 19.0702,
      longitude: 72.8228,
    ),
    startingPointLat: 19.0702,
    startingPointLng: 72.8228,
    locationDetails: 'Meet by the jetty',
    eventFormat: const EventFormatSnapshot.socialRun(),
    distanceKm: 5,
    pace: PaceLevel.easy,
    bookedCount: 12,
    capacityLimit: 16,
    priceInPaise: 0,
    description: 'An easy 5K along the Bandra seafront with coffee after.',
  ),
  _hostEvent.copyWith(
    id: 'host-club-detail-run-15',
    organizerId: _hostOrganizerDetailReferenceOrganizer.id,
    startTime: DateTime(2025, 6, 21, 6, 30),
    endTime: DateTime(2025, 6, 21, 8),
    meetingPoint: 'Carter Road jetty',
    meetingLocation: const EventMeetingLocation(
      name: 'Carter Road jetty',
      address: 'Carter Road, Bandra West',
      latitude: 19.0702,
      longitude: 72.8228,
    ),
    startingPointLat: 19.0702,
    startingPointLng: 72.8228,
    eventFormat: const EventFormatSnapshot.socialRun(),
    distanceKm: 5,
    pace: PaceLevel.easy,
    bookedCount: 8,
    capacityLimit: 16,
    priceInPaise: 0,
  ),
  _hostEvent.copyWith(
    id: 'host-club-detail-run-16',
    organizerId: _hostOrganizerDetailReferenceOrganizer.id,
    startTime: DateTime(2025, 6, 28, 6, 30),
    endTime: DateTime(2025, 6, 28, 8),
    meetingPoint: 'Carter Road jetty',
    meetingLocation: const EventMeetingLocation(
      name: 'Carter Road jetty',
      address: 'Carter Road, Bandra West',
      latitude: 19.0702,
      longitude: 72.8228,
    ),
    startingPointLat: 19.0702,
    startingPointLng: 72.8228,
    eventFormat: const EventFormatSnapshot.socialRun(),
    distanceKm: 5,
    pace: PaceLevel.easy,
    bookedCount: 0,
    capacityLimit: 16,
    priceInPaise: 0,
  ),
];

UploadedPhoto _hostOrganizerDetailPhoto(String id, int position) {
  return UploadedPhoto(
    id: id,
    url: _organizerHeroPortraitAssetPath,
    storagePath: 'fixtures/$id.jpg',
    thumbnailUrl: _organizerHeroPortraitAssetPath,
    thumbnailStoragePath: 'fixtures/$id-thumb.jpg',
    position: position,
    createdAt: DateTime(2025, 1, 12),
    updatedAt: DateTime(2025, 1, 12),
  );
}

final _matchesListProfiles = [
  matchChatOtherProfile,
  captureFixtures.publicProfile('nyc_sofia_martinez_003'),
  captureFixtures.publicProfile('nyc_priya_desai_007'),
];

final _matchesListMatches = [
  matchChatMatch,
  Match(
    id: 'match-list-new-sofia',
    user1Id: matchChatViewerUid,
    user2Id: _matchesListProfiles[1].uid,
    eventIds: ['event-discovery-pickle-open'],
    createdAt: DateTime(2026, 5, 30, 19, 12),
    unreadCounts: const {matchChatViewerUid: 0},
  ),
  Match(
    id: 'match-list-priya',
    user1Id: _matchesListProfiles[2].uid,
    user2Id: matchChatViewerUid,
    eventIds: ['event-dashboard-next'],
    createdAt: DateTime(2026, 5, 30, 8, 55),
    lastMessageAt: DateTime(2026, 5, 30, 10, 8),
    lastMessagePreview: 'Next dawn loop, same coffee place?',
    lastMessageSenderId: _matchesListProfiles[2].uid,
    unreadCounts: const {matchChatViewerUid: 2},
  ),
];

final _matchesListMatchRepository = CaptureMatchRepository(
  matches: _matchesListMatches,
);

final _eventSuccessCompanionEvent = buildEvent(
  id: 'event-success-companion-capture',
  organizerId: _dashboardJoinedOrganizer.id,
  startTime: DateTime(2026, 5, 31, 9, 20),
  endTime: DateTime(2026, 5, 31, 10, 30),
  meetingPoint: 'Bandra Fort gate',
  bookedCount: 18,
  checkedInCount: 0,
  capacityLimit: 22,
  description:
      'A live event guide for arrivals, prompts, and post-run openers.',
);

final _eventSuccessCompanionPlan = EventSuccessPlan.defaultForEvent(
  _eventSuccessCompanionEvent,
  now: _captureNow,
);

final _eventSuccessCompanionParticipation = buildEventParticipation(
  event: _eventSuccessCompanionEvent,
  uid: captureViewerUid,
  createdAt: DateTime(2026, 5, 29, 9),
);

List<Object> _eventSuccessCompanionRouteProviderOverrides({
  AsyncValue<String?> uidValue = const AsyncData<String?>(captureViewerUid),
  AsyncValue<Event?>? eventValue,
  AsyncValue<UserProfile?>? profileValue,
  AsyncValue<EventParticipation?>? participationValue,
  AsyncValue<EventSuccessPlan?>? planValue,
}) {
  return [
    uidProvider.overrideWithValue(uidValue),
    watchEventProvider(_eventSuccessCompanionEvent.id).overrideWithValue(
      eventValue ?? AsyncData<Event?>(_eventSuccessCompanionEvent),
    ),
    watchUserProfileProvider.overrideWithValue(
      profileValue ?? AsyncData<UserProfile?>(captureViewer),
    ),
    watchEventParticipationProvider(
      _eventSuccessCompanionEvent.id,
      captureViewerUid,
    ).overrideWithValue(
      participationValue ??
          AsyncData<EventParticipation?>(_eventSuccessCompanionParticipation),
    ),
    watchEventSuccessPlanProvider(
      _eventSuccessCompanionEvent.id,
    ).overrideWithValue(
      planValue ?? AsyncData<EventSuccessPlan?>(_eventSuccessCompanionPlan),
    ),
    eventSuccessCompanionClockProvider.overrideWithValue(
      AsyncData<DateTime>(_captureNow),
    ),
    eventSuccessLiveEffectsControllerProvider.overrideWith(
      (ref) => NoopEventSuccessLiveEffectsController(),
    ),
  ];
}

final _eventSuccessMotionParityAnchor = DateTime.fromMillisecondsSinceEpoch(
  1786703400000,
);

final _eventSuccessMotionParityEvent = EventSuccessCompanionFixtures.racketEvent
    .copyWith(
      id: 'event-parity-2026',
      checkedInCount: 24,
      startTime: _eventSuccessMotionParityAnchor.subtract(
        const Duration(hours: 1),
      ),
      endTime: _eventSuccessMotionParityAnchor.add(const Duration(hours: 1)),
    );

final _eventSuccessMotionParityPlan = EventSuccessCompanionFixtures
    .revealCountingDownPlan
    .copyWith(
      id: 'event-parity-2026',
      eventId: 'event-parity-2026',
      activeRevealRoundIndex: 2,
      revealStartedAt: _eventSuccessMotionParityAnchor,
    );

NetworkException _eventSuccessCompanionOfflineException({
  required String action,
}) {
  return obviousOfflineException(
    context: BackendErrorContext(
      service: BackendService.firestore,
      action: action,
      resource: 'eventSuccessCompanion',
    ),
  );
}

final _reviewHistoryEvents = [
  captureFixtures.captureEvent(
    id: 'event-review-history-dawn',
    organizer: _dashboardJoinedOrganizer,
    startTime: DateTime(2026, 5, 24, 7),
    endTime: DateTime(2026, 5, 24, 8, 10),
    meetingPoint: 'Carter Road Amphitheatre',
    bookedCount: 18,
    checkedInCount: 16,
    capacityLimit: 22,
    description: 'A completed social run with a warm review.',
  ),
  captureFixtures.captureEvent(
    id: 'event-review-history-table',
    organizer: _dashboardHostOrganizer,
    startTime: DateTime(2026, 5, 18, 20),
    endTime: DateTime(2026, 5, 18, 22),
    meetingPoint: 'Lantern Lane Cafe',
    activityKind: ActivityKind.dinner,
    distanceKm: 0,
    checkedInCount: 12,
    capacityLimit: 16,
    priceInPaise: 120000,
    description: 'A hosted table with structured prompts and warm exits.',
  ),
  captureFixtures.captureEvent(
    id: 'event-review-history-walk',
    organizer: _dashboardJoinedOrganizer,
    startTime: DateTime(2026, 5, 11, 8),
    endTime: DateTime(2026, 5, 11, 9),
    meetingPoint: 'Bandra Fort gate',
    activityKind: ActivityKind.walking,
    distanceKm: 3,
    bookedCount: 20,
    checkedInCount: 18,
    capacityLimit: 28,
    description: 'A low-pressure walk with a coffee handoff after.',
  ),
];

final _reviewHistoryReviews = captureFixtures.reviewsByViewer(
  events: _reviewHistoryEvents,
  reviewerUserId: captureViewerUid,
  reviewerName: captureViewer.name,
  firstCreatedAt: DateTime(2026, 5, 25),
);

final _reviewHistoryMissingContextReviews = [
  Review(
    id: 'review-history-missing-event',
    organizerId: _dashboardJoinedOrganizer.id,
    eventId: 'event-review-history-missing',
    reviewerUserId: captureViewerUid,
    reviewerName: captureViewer.name,
    rating: 4,
    comment: 'Still worth remembering, even without event context.',
    createdAt: DateTime(2026, 5, 12),
  ),
  Review(
    id: 'review-history-legacy-club',
    organizerId: _dashboardJoinedOrganizer.id,
    reviewerUserId: captureViewerUid,
    reviewerName: captureViewer.name,
    rating: 5,
    comment: 'A legacy club review with no event attached.',
    createdAt: DateTime(2026, 5, 5),
  ),
];

List<Object> _reviewsHistoryProviderOverrides({
  AsyncValue<String?> uid = const AsyncData(captureViewerUid),
  Stream<UserProfile?>? profileStream,
  AsyncValue<List<Review>>? reviews,
  AsyncValue<List<Event>>? events,
}) {
  final effectiveReviews = reviews ?? AsyncData(_reviewHistoryReviews);
  final overrides = <Object>[
    uidProvider.overrideWithValue(uid),
    watchUserProfileProvider.overrideWith(
      (ref) => profileStream ?? Stream.value(captureViewer),
    ),
  ];
  final viewerUid = switch (uid) {
    AsyncData(:final value) => value,
    _ => null,
  };
  if (viewerUid == null) return overrides;

  overrides.add(
    watchReviewsByUserProvider(viewerUid).overrideWithValue(effectiveReviews),
  );

  final reviewValues = switch (effectiveReviews) {
    AsyncData(:final value) => value,
    _ => null,
  };
  if (reviewValues == null || reviewValues.isEmpty) return overrides;

  final eventIds = ReviewsHistoryState.eventIdsFor(reviewValues);
  if (eventIds.isEmpty) return overrides;

  final AsyncValue<List<Event>> effectiveEvents =
      events ??
      AsyncData([
        for (final event in _reviewHistoryEvents)
          if (eventIds.contains(event.id)) event,
      ]);
  overrides.add(
    watchOwnEventCardsForEventsProvider(
      OwnEventCardsQuery(uid: viewerUid, eventIds: eventIds),
    ).overrideWithValue(_captureCardsById(effectiveEvents)),
  );

  return overrides;
}

/// The morning after [_eventRecapEvent]: every recap capture shows this moment.
final _eventRecapNow = DateTime(2026, 6, 14, 7);

final _eventRecapEvent = captureFixtures.captureEvent(
  id: 'event-recap-capture',
  organizer: _dashboardJoinedOrganizer,
  startTime: _eventRecapNow.subtract(const Duration(hours: 11)),
  endTime: _eventRecapNow.subtract(const Duration(hours: 10)),
  meetingPoint: 'Carter Road Amphitheatre',
  bookedCount: 12,
  checkedInCount: 10,
  capacityLimit: 18,
  description: 'A completed run with enough remembered people for recap.',
);

final _eventRecapProfiles = [
  ..._matchesListProfiles,
  ...captureFixtures.publicProfiles(const [
    'nyc_aisha_williams_005',
    'nyc_marcus_chen_008',
  ]),
];

final _eventRecapParticipations = [
  buildEventParticipation(
    event: _eventRecapEvent,
    uid: captureViewerUid,
    status: EventParticipationStatus.attended,
    createdAt: DateTime(2026, 5, 30, 7),
  ),
  for (final profile in _eventRecapProfiles)
    buildEventParticipation(
      event: _eventRecapEvent,
      uid: profile.uid,
      status: EventParticipationStatus.attended,
      createdAt: DateTime(2026, 5, 30, 7, 5),
    ),
];

EventRecapViewModel _eventRecapViewModel({
  List<String>? attendeeIds,
  int? checkedInCount,
}) {
  return EventRecapViewModel(
    event: _eventRecapEvent,
    attendeeIds:
        attendeeIds ?? [for (final profile in _eventRecapProfiles) profile.uid],
    checkedInCount: checkedInCount ?? _eventRecapParticipations.length,
  );
}

Map<String, PublicProfile> _eventRecapRosterProfiles({
  Set<String> missingProfileIds = const <String>{},
}) {
  return {
    for (final profile in _eventRecapProfiles)
      if (!missingProfileIds.contains(profile.uid)) profile.uid: profile,
  };
}

final _eventRecapNextEvent = captureFixtures.captureEvent(
  id: 'event-recap-next-capture',
  organizer: _dashboardJoinedOrganizer,
  // Two days out, so its weekday-based title never matches the event just
  // attended (11 hours ago) on the same screen.
  startTime: _eventRecapNow.add(const Duration(days: 2)),
  endTime: _eventRecapNow.add(const Duration(days: 2, hours: 1)),
  meetingPoint: 'Carter Road Amphitheatre',
  bookedCount: 9,
  capacityLimit: 18,
  description: 'The next easy loop from the same club.',
);

Widget _eventRecapCapture(BuildContext context) =>
    EventRecapScreen(eventId: _eventRecapEvent.id, now: _eventRecapNow);

List<Object> _eventRecapProviderOverrides({
  EventSuccessFeedback? feedback,
  Set<String> followedOrganizerIds = const <String>{},
  AsyncValue<EventRecapViewModel?>? recapValue,
  Map<String, PublicProfile>? rosterProfiles,
  AsyncValue<Map<String, PublicProfile>>? rosterProfilesValue,
  List<EventHostPhoto> hostPhotos = const <EventHostPhoto>[],
  bool guestPhotos = false,
}) {
  final resolvedRecapValue =
      recapValue ?? AsyncData<EventRecapViewModel?>(_eventRecapViewModel());
  final attendeeIds = switch (resolvedRecapValue) {
    AsyncData<EventRecapViewModel?>(:final value) =>
      value?.attendeeIds ?? const <String>[],
    _ => const <String>[],
  };

  final eventId = _eventRecapEvent.id;
  final now = _eventRecapNow;
  return <Object>[
    eventRecapViewModelProvider(
      eventId,
    ).overrideWith((ref) => resolvedRecapValue),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream<UserProfile?>.value(
        buildSocialReadyUser(uid: captureViewerUid, name: 'Rohan Mehta'),
      ),
    ),
    watchOrganizerProvider(
      _dashboardJoinedOrganizer.id,
    ).overrideWith((ref) => Stream.value(_dashboardJoinedOrganizer)),
    watchEventParticipationProvider(
      eventId,
      captureViewerUid,
    ).overrideWith((ref) => Stream.value(_eventRecapParticipations.first)),
    watchUserEventSuccessFeedbackProvider(
      eventId: eventId,
      uid: captureViewerUid,
    ).overrideWith((ref) => Stream<EventSuccessFeedback?>.value(feedback)),
    watchUserEventSuccessAssignmentProvider(
      eventId: eventId,
      uid: captureViewerUid,
    ).overrideWith(
      (ref) => Stream<EventSuccessAssignment?>.value(
        _hostManageAssignment(
          event: _eventRecapEvent,
          uid: captureViewerUid,
          label: 'Pod 3',
          title: 'Pace pod 3',
          peerUids: [
            for (final profile in _eventRecapProfiles.take(2)) profile.uid,
          ],
          now: now,
        ),
      ),
    ),
    eventChatAccessProvider(eventId).overrideWith(
      (ref) async => EventChatAccess(
        eventId: eventId,
        title: _eventRecapEvent.title,
        organizerId: _eventRecapEvent.organizerId,
        roomStatus: 'open',
        roomRevision: 1,
        membershipStatus: 'joined',
        membershipRevision: 1,
        canManage: false,
        canJoin: true,
        canReadMessages: true,
        closesAtMillis: _eventRecapEvent.endTime
            .add(const Duration(days: 7))
            .millisecondsSinceEpoch,
        profileClaimRequired: false,
        termsVersion: 'event-chat-v1',
      ),
    ),
    watchActiveEventsForOrganizerProvider(
      ActiveOrganizerEventsQuery(
        organizerId: _eventRecapEvent.organizerId,
        day: now,
      ),
    ).overrideWith((ref) => Stream.value([_eventRecapNextEvent])),
    currentUserFollowedOrganizerIdsProvider.overrideWithValue(
      AsyncData(followedOrganizerIds),
    ),
    publicProfilesByIdsProvider(
      PublicProfilesQuery(attendeeIds),
    ).overrideWithValue(
      rosterProfilesValue ??
          AsyncData(rosterProfiles ?? _eventRecapRosterProfiles()),
    ),
    isObviouslyOfflineProvider.overrideWithValue(false),
    eventHostPhotoAlbumProvider(eventId).overrideWith(
      (ref) async =>
          _eventRecapHostPhotoAlbum(eventId, hostPhotos, open: guestPhotos),
    ),
  ];
}

/// The photos as a checked-in guest sees them; an empty list is what every
/// guest sees before anyone shares any. [open] when guests can add their own.
EventHostPhotoAlbum _eventRecapHostPhotoAlbum(
  String eventId,
  List<EventHostPhoto> photos, {
  required bool open,
}) => EventHostPhotoAlbum(
  eventId: eventId,
  organizerName: _dashboardJoinedOrganizer.name,
  access: EventHostPhotoAccess.guest,
  maxPhotos: 20,
  open: open,
  guestPhotos: open,
  photos: photos,
  urlsExpireAt: DateTime(2030),
);

/// Four event scenes, the first the guest's own and still waiting.
final _eventRecapHostPhotos = <EventHostPhoto>[
  for (final (index, path) in _eventScenePhotoAssetPaths.indexed)
    EventHostPhoto(
      photoId: 'capture-guest-photo-$index',
      thumbnailUrl: path,
      displayUrl: path,
      width: _eventScenePhotoSizes[index].$1,
      height: _eventScenePhotoSizes[index].$2,
      uploadedByUid: 'capture-host',
      createdAt: DateTime(2026, 5, 30, 8, index),
      fromGuest: index.isEven,
      mine: index == 0,
      held: index == 0,
    ),
];

Future<void> _driveEventRecapToHostPhotos(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('event-photos')),
    320,
    scrollable: findVerticalScrollable(
      within: find.byKey(const ValueKey('after-event-screen')),
    ),
  );
  await pumpFeatureUi(tester);
}

class _CaptureFailingSwipeRepository extends Fake implements SwipeRepository {
  @override
  Future<void> recordSwipe({required Swipe swipe}) async =>
      throw StateError('Capture pick failed');
}

/// Presses Pick beside the first person, which the repository refuses.
Future<void> _driveEventRecapPick(WidgetTester tester) async {
  final pick = find.descendant(
    of: find.byKey(SwipeKeys.afterEventPerson(_eventRecapProfiles[0].uid)),
    matching: find.text('Pick'),
  );
  await tester.scrollUntilVisible(
    pick,
    320,
    scrollable: findVerticalScrollable(
      within: find.byKey(const ValueKey('after-event-screen')),
    ),
  );
  await Scrollable.ensureVisible(tester.element(pick), alignment: 0.6);
  await tester.pump();
  await tester.tap(pick);
  await pumpFeatureUi(tester);
}

final _activityScreenNotifications = UtilitySurfaceFixtures.notifications;

enum _ActivityMarkAllReadCaptureMode { pending, error }

class _ActivityMarkAllReadCapture extends ConsumerStatefulWidget {
  const _ActivityMarkAllReadCapture({required this.mode});

  final _ActivityMarkAllReadCaptureMode mode;

  @override
  ConsumerState<_ActivityMarkAllReadCapture> createState() =>
      _ActivityMarkAllReadCaptureState();
}

class _ActivityMarkAllReadCaptureState
    extends ConsumerState<_ActivityMarkAllReadCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _untilFollowed();
      if (!mounted || _started) return;
      _started = true;
      ActivityController.markAllReadMutation.reset(ref);
      switch (widget.mode) {
        case _ActivityMarkAllReadCaptureMode.pending:
          _runPending(ActivityController.markAllReadMutation);
          break;
        case _ActivityMarkAllReadCaptureMode.error:
          _runError(ActivityController.markAllReadMutation);
          break;
      }
    });
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation) {
    mutation
        .run(ref, (_) async => throw StateError('Capture mark all read failed'))
        .ignore();
  }

  @override
  Widget build(BuildContext context) => const ActivityScreen();
}

class _ActivityDeepLinkErrorCapture extends StatefulWidget {
  const _ActivityDeepLinkErrorCapture();

  @override
  State<_ActivityDeepLinkErrorCapture> createState() =>
      _ActivityDeepLinkErrorCaptureState();
}

class _ActivityDeepLinkErrorCaptureState
    extends State<_ActivityDeepLinkErrorCapture> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shown) return;
      _shown = true;
      showCatchNoticeError(
        context,
        const ExternalActionException('That didn’t open. Try again.'),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const ActivityScreen();
}

final _paymentHistoryPayments = UtilitySurfaceFixtures.payments;

final _paymentHistoryEvents = [
  for (var index = 0; index < _paymentHistoryPayments.length; index += 1)
    _paymentHistoryEventFor(_paymentHistoryPayments[index], index),
];

Event _paymentHistoryEventFor(Payment payment, int index) {
  final start = UtilitySurfaceFixtures.now.add(
    Duration(days: index + 2, hours: index),
  );
  return UtilitySurfaceFixtures.event.copyWith(
    id: payment.eventId,
    startTime: start,
    endTime: start.add(const Duration(hours: 1, minutes: 30)),
    priceInPaise: payment.amount,
  );
}

List<Object> _paymentHistoryProviderOverrides({
  AsyncValue<String?> uid = const AsyncData(UtilitySurfaceFixtures.viewerUid),
  AsyncValue<List<Payment>>? payments,
  AsyncValue<List<Event>>? events,
}) {
  final effectivePayments = payments ?? AsyncData(_paymentHistoryPayments);
  final overrides = <Object>[uidProvider.overrideWithValue(uid)];
  final viewerUid = switch (uid) {
    AsyncData(:final value) => value,
    _ => null,
  };
  if (viewerUid == null) return overrides;

  overrides.add(
    watchPaymentsForUserProvider(
      viewerUid,
    ).overrideWithValue(effectivePayments),
  );

  final paymentValues = switch (effectivePayments) {
    AsyncData(:final value) => value,
    _ => null,
  };
  if (paymentValues == null || paymentValues.isEmpty) return overrides;

  final eventIds = {for (final payment in paymentValues) payment.eventId};
  final AsyncValue<List<Event>> effectiveEvents =
      events ??
      AsyncData([
        for (final event in _paymentHistoryEvents)
          if (eventIds.contains(event.id)) event,
      ]);
  overrides.add(
    watchOwnEventCardsForEventsProvider(
      OwnEventCardsQuery(uid: viewerUid, eventIds: eventIds),
    ).overrideWithValue(_captureCardsById(effectiveEvents)),
  );

  return overrides;
}

class _EventPaymentMethodSheetCapture extends StatelessWidget {
  const _EventPaymentMethodSheetCapture();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(
      alignment: Alignment.bottomCenter,
      child: OrganizerPaymentMethodSheet(
        amountPaise: 50000,
        currency: 'INR',
        providerLabel: 'Razorpay',
        refundDeadline: DateTime(2026, 11, 1, 19),
      ),
    ),
  );
}

class _PaymentReceiptSheetCapture extends StatelessWidget {
  const _PaymentReceiptSheetCapture({required this.payment});

  final Payment payment;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: PaymentReceiptSheet(
          payment: payment,
          eventTitle: UtilitySurfaceFixtures.eventTitleForPayment(payment),
          onHelp: payment.signUpFailed ? () {} : null,
        ),
      ),
    );
  }
}

class _PaymentSupportNoticeCapture extends StatefulWidget {
  const _PaymentSupportNoticeCapture({required this.payment});

  final Payment payment;

  @override
  State<_PaymentSupportNoticeCapture> createState() =>
      _PaymentSupportNoticeCaptureState();
}

class _PaymentSupportNoticeCaptureState
    extends State<_PaymentSupportNoticeCapture> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shown) return;
      _shown = true;
      showCatchNotice(
        context,
        'Please contact Catch support for assistance with this booking.',
        tone: CatchNoticeTone.warning,
      );
    });
  }

  @override
  Widget build(BuildContext context) =>
      _PaymentReceiptSheetCapture(payment: widget.payment);
}

final _settingsBlockedUsers = UtilitySurfaceFixtures.blockedUsers;

List<Object> _settingsAccountProviderOverrides({
  Stream<UserProfile?>? profileStream,
  Stream<List<BlockedUser>>? blockedUsersStream,
  List<BlockedUser> blockedUsers = const <BlockedUser>[],
  Map<String, PublicProfile> publicProfiles = const <String, PublicProfile>{},
}) {
  final profileQuery = PublicProfilesQuery(
    blockedUsers.map((blocked) => blocked.uid),
  );
  return <Object>[
    uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
    watchMyHostMembershipsProvider(
      captureViewerUid,
    ).overrideWith((ref) => Stream.value(const [])),
    watchUserProfileProvider.overrideWith(
      (ref) => profileStream ?? Stream.value(captureViewer),
    ),
    watchBlockedUsersProvider.overrideWith(
      (ref) => blockedUsersStream ?? Stream.value(blockedUsers),
    ),
    publicProfilesByIdsProvider(
      profileQuery,
    ).overrideWith((ref) async => publicProfiles),
  ];
}

Future<bool> _capturePendingExternalLauncher(Uri uri, {Object? mode}) =>
    Completer<bool>().future;

Future<bool> _captureFailedExternalLauncher(Uri uri, {Object? mode}) async =>
    false;

Future<void> _driveEventLocationDirections(WidgetTester tester) async {
  await tester.tap(find.text('Get directions'));
  await tester.pump();
}

Future<void> _driveSettingsHelp(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(SettingsKeys.helpSupportRow));
  await tester.pump();
  await tester.tap(find.byKey(SettingsKeys.helpSupportRow));
  await tester.pump();
}

Future<void> _driveSettingsPreference(WidgetTester tester) async {
  await tester.tap(find.byKey(SettingsKeys.messagesSwitch));
  await pumpFeatureUi(tester);
}

Future<void> _resetSettingsHelpLink(WidgetTester tester) async =>
    AppConfig.resetLegalUrlDefinesOverrideForTesting();

/// Settings with a help page configured, as the release builds have, so the
/// external-link captures can open it.
class _SettingsWithHelpLinkCapture extends StatefulWidget {
  const _SettingsWithHelpLinkCapture();

  @override
  State<_SettingsWithHelpLinkCapture> createState() =>
      _SettingsWithHelpLinkCaptureState();
}

class _SettingsWithHelpLinkCaptureState
    extends State<_SettingsWithHelpLinkCapture> {
  @override
  void initState() {
    super.initState();
    AppConfig.overrideLegalUrlDefinesForTesting(const {
      'CATCH_HELP_URL': 'https://example.com/help/',
    });
  }

  @override
  Widget build(BuildContext context) => const SettingsScreen();
}

enum _SettingsMutationCaptureMode {
  preferencePending,
  deletePending,
  deleteError,
  deleteOffline,
  signOutPending,
  signOutError,
  signOutOffline,
  unblockPending,
  unblockError,
  unblockOffline,
}

class _SettingsMutationCapture extends ConsumerStatefulWidget {
  const _SettingsMutationCapture({required this.mode});

  final _SettingsMutationCaptureMode mode;

  @override
  ConsumerState<_SettingsMutationCapture> createState() =>
      _SettingsMutationCaptureState();
}

class _SettingsMutationCaptureState
    extends ConsumerState<_SettingsMutationCapture> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _untilFollowed();
      if (!mounted || _started) return;
      _started = true;
      _resetMutations();
      _seed();
    });
  }

  void _resetMutations() {
    SettingsController.savePreferenceMutation.reset(ref);
    SettingsController.requestAccountDeletionMutation.reset(ref);
    SettingsController.unblockUserMutation(
      _settingsBlockedUsers.first.uid,
    ).reset(ref);
    AuthSessionController.signOutMutation.reset(ref);
  }

  void _seed() {
    switch (widget.mode) {
      case _SettingsMutationCaptureMode.preferencePending:
        _runPending(SettingsController.savePreferenceMutation);
        break;
      case _SettingsMutationCaptureMode.deletePending:
        _runPending(SettingsController.requestAccountDeletionMutation);
        break;
      case _SettingsMutationCaptureMode.deleteError:
        _runError(
          SettingsController.requestAccountDeletionMutation,
          StateError('Capture delete account failed'),
        );
        break;
      case _SettingsMutationCaptureMode.deleteOffline:
        _runError(
          SettingsController.requestAccountDeletionMutation,
          obviousOfflineException(),
        );
        break;
      case _SettingsMutationCaptureMode.signOutPending:
        _runPending(AuthSessionController.signOutMutation);
        break;
      case _SettingsMutationCaptureMode.signOutError:
        _runError(
          AuthSessionController.signOutMutation,
          StateError('Capture sign out failed'),
        );
        break;
      case _SettingsMutationCaptureMode.signOutOffline:
        _runError(
          AuthSessionController.signOutMutation,
          obviousOfflineException(),
        );
        break;
      case _SettingsMutationCaptureMode.unblockPending:
        _runPending(
          SettingsController.unblockUserMutation(
            _settingsBlockedUsers.first.uid,
          ),
        );
        break;
      case _SettingsMutationCaptureMode.unblockError:
        _runError(
          SettingsController.unblockUserMutation(
            _settingsBlockedUsers.first.uid,
          ),
          StateError('Capture unblock failed'),
        );
        break;
      case _SettingsMutationCaptureMode.unblockOffline:
        _runError(
          SettingsController.unblockUserMutation(
            _settingsBlockedUsers.first.uid,
          ),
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
  Widget build(BuildContext context) => switch (widget.mode) {
    _SettingsMutationCaptureMode.unblockPending ||
    _SettingsMutationCaptureMode.unblockError ||
    _SettingsMutationCaptureMode.unblockOffline => const BlockedPeopleScreen(),
    _ => const SettingsScreen(),
  };
}

enum _AuthCaptureMode {
  phoneEntry,
  phoneValid,
  otpEntry,
  otpPartial,
  resendReady,
  countryCodeAustralia,
  sendCodePending,
  sendCodeError,
  verifyCodePending,
  verifyCodeError,
  resendPending,
  resendError;

  /// Whether the picture is of the step that asks for the code.
  bool get opensCodeStep => switch (this) {
    phoneEntry ||
    phoneValid ||
    countryCodeAustralia ||
    sendCodePending ||
    sendCodeError => false,
    otpEntry ||
    otpPartial ||
    resendReady ||
    verifyCodePending ||
    verifyCodeError ||
    resendPending ||
    resendError => true,
  };
}

class _AuthCapture extends StatelessWidget {
  const _AuthCapture({this.mode = _AuthCaptureMode.phoneEntry});

  final _AuthCaptureMode mode;

  @override
  Widget build(BuildContext context) {
    final initialCode = switch (mode) {
      _AuthCaptureMode.otpPartial => '137',
      _AuthCaptureMode.verifyCodePending ||
      _AuthCaptureMode.verifyCodeError => '137289',
      _ => '',
    };
    final initialPhoneNumber = switch (mode) {
      _AuthCaptureMode.phoneValid ||
      _AuthCaptureMode.sendCodePending ||
      _AuthCaptureMode.sendCodeError => '9876543210',
      _ => '',
    };
    return _AuthCaptureSeeder(
      mode: mode,
      child: AuthScreen(
        initialPhoneNumber: initialPhoneNumber,
        initialOtpCode: initialCode,
        initialResendSeconds: mode == _AuthCaptureMode.resendReady ? 0 : null,
        animateEntrance: false,
      ),
    );
  }
}

final _authProviderOverrides = <Object>[
  authRepositoryProvider.overrideWithValue(const _CaptureAuthRepository()),
  authInitialCountryDialCodeProvider.overrideWithValue('+91'),
];

final _authAustraliaProviderOverrides = <Object>[
  authRepositoryProvider.overrideWithValue(const _CaptureAuthRepository()),
  authInitialCountryDialCodeProvider.overrideWithValue('+61'),
];

const _authCountryFlags = <ImageProvider<Object>>[
  AssetImage('flags/in.png', package: 'country_code_picker'),
  AssetImage('flags/au.png', package: 'country_code_picker'),
];

final _onboardingCaptureProfileNoPhotos = ProfileSurfaceFixtures.viewer
    .copyWith(profileComplete: false, profilePhotos: const []);

final _onboardingCaptureProfileOnePhoto = ProfileSurfaceFixtures.viewer
    .copyWith(
      profileComplete: false,
      profilePhotos: ProfileSurfaceFixtures.viewer.profilePhotos
          .take(1)
          .toList(growable: false),
    );

final _onboardingCaptureProfileReadyPhotos = ProfileSurfaceFixtures.viewer
    .copyWith(
      profileComplete: false,
      profilePhotos: ProfileSurfaceFixtures.viewer.profilePhotos
          .take(2)
          .toList(growable: false),
    );

final _onboardingCaptureProfileNoPrompts = ProfileSurfaceFixtures.viewer
    .copyWith(profileComplete: false, profilePrompts: const []);

final _onboardingCaptureProfilePartialPrompts = ProfileSurfaceFixtures.viewer
    .copyWith(
      profileComplete: false,
      profilePrompts: _onboardingPromptAnswers(
        'A low-pressure loop that ends with a table everyone can hear.',
      ),
    );

final _onboardingCaptureProfileCompletePrompts = ProfileSurfaceFixtures.viewer
    .copyWith(
      profileComplete: false,
      profilePrompts: _onboardingPromptAnswers(
        'A golden-hour 5K, filter coffee, and no rushed exits.',
        'Saturday starts outside, detours through a bookshop, and ends with chaat.',
        'Tell me your favourite route and I will remember the coffee stop.',
      ),
    );

final _onboardingCaptureProfileLongPrompts = ProfileSurfaceFixtures.viewer.copyWith(
  profileComplete: false,
  profilePrompts: _onboardingPromptAnswers(
    'A small group run where everyone knows the route, nobody sprints the '
        'first kilometer, and the table afterward has enough time for real '
        'conversation.',
    'I am happiest when Saturday starts outside, detours through a bookshop, '
        'and ends with friends arguing over where the best chaat actually is.',
    'The green flag is someone who can make an ordinary weekday plan feel '
        'specific, calm, and worth showing up for.',
  ),
);

final _onboardingCaptureDraft = OnboardingDraft(
  step: OnboardingStep.likes.index,
  draftVersion: 3,
  firstName: ProfileSurfaceFixtures.viewer.firstName,
  lastName: ProfileSurfaceFixtures.viewer.lastName,
  dateOfBirth: ProfileSurfaceFixtures.viewer.dateOfBirth,
  phoneNumber: '9876543210',
  gender: ProfileSurfaceFixtures.viewer.gender,
  interestedInGenders: ProfileSurfaceFixtures.viewer.interestedInGenders,
  instagramHandle: ProfileSurfaceFixtures.viewer.instagramHandle,
  profilePrompts: ProfileSurfaceFixtures.viewer.profilePrompts,
);

List<ProfilePromptAnswer> _onboardingPromptAnswers(
  String first, [
  String? second,
  String? third,
]) {
  final answers = <String>[first, ?second, ?third];
  return [
    for (final entry in answers.indexed)
      profilePromptAnswerFor(
        definition: profilePromptDefinition(defaultProfilePromptIds[entry.$1]),
        answer: entry.$2,
      ),
  ];
}

enum _OnboardingCaptureMode {
  routeDefault,
  savedDraft,
  about,
  aboutFilled,
  likes,
  likesPicked,
  city,
  cityLaunchingSoon,
  photos,
  photosUploadFailure,
  prompts,
  saveProfilePending,
  saveProfileError,
  completePromptsPending,
  completePromptsError,
}

class _OnboardingCapture extends StatelessWidget {
  const _OnboardingCapture({
    this.mode = _OnboardingCaptureMode.routeDefault,
    this.profileCompletionOnly = false,
    this.completionReason,
    this.profilePrompts = const <ProfilePromptAnswer>[],
  });

  final _OnboardingCaptureMode mode;
  final bool profileCompletionOnly;
  final ProfileCompletionReason? completionReason;

  /// The answers the prompts step opens with, from the capture's profile.
  final List<ProfilePromptAnswer> profilePrompts;

  @override
  Widget build(BuildContext context) {
    return _OnboardingCaptureSeeder(
      mode: mode,
      profilePrompts: profilePrompts,
      child: OnboardingScreen(
        profileCompletionOnly: profileCompletionOnly,
        completionReason: completionReason,
      ),
    );
  }
}

List<Object> _onboardingProviderOverrides({
  String? uid = ProfileSurfaceFixtures.viewerUid,
  UserProfile? profile,
  OnboardingDraft? draft,
  Set<int> uploadLoadingIndices = const <int>{},
  bool useRealPhotoUploadController = false,
}) {
  final effectiveProfile = uid == null ? null : profile;
  return [
    captureAnalyticsOverride,
    uidProvider.overrideWithValue(AsyncData<String?>(uid)),
    watchUserProfileProvider.overrideWith(
      (ref) => Stream<UserProfile?>.value(effectiveProfile),
    ),
    userProfileRepositoryProvider.overrideWithValue(
      ProfileFixtureUserProfileRepository(profile: effectiveProfile),
    ),
    authRepositoryProvider.overrideWithValue(
      _CaptureAuthRepository(
        currentUser: uid == null
            ? null
            : _CaptureAuthUser(uid: uid, phoneNumber: '+919876543210'),
      ),
    ),
    onboardingDraftRepositoryProvider.overrideWithValue(
      _CaptureOnboardingDraftRepository(draft),
    ),
    cityListProvider.overrideWith((ref) async => launchedDefaultCityData),
    if (!useRealPhotoUploadController)
      photoUploadControllerProvider.overrideWithValue(
        photosUploadingAt(uploadLoadingIndices),
      ),
  ];
}

List<Object> _onboardingUploadFailureProviderOverrides() {
  return [
    ..._onboardingProviderOverrides(
      profile: _onboardingCaptureProfileOnePhoto,
      useRealPhotoUploadController: true,
    ),
    imageUploadRepositoryProvider.overrideWithValue(
      _CaptureFailingImageUploadRepository(),
    ),
    errorLoggerProvider.overrideWithValue(CaptureSilentErrorLogger()),
  ];
}

class _OnboardingCaptureSeeder extends ConsumerStatefulWidget {
  const _OnboardingCaptureSeeder({
    required this.mode,
    required this.profilePrompts,
    required this.child,
  });

  final _OnboardingCaptureMode mode;
  final List<ProfilePromptAnswer> profilePrompts;
  final Widget child;

  @override
  ConsumerState<_OnboardingCaptureSeeder> createState() =>
      _OnboardingCaptureSeederState();
}

class _OnboardingCaptureSeederState
    extends ConsumerState<_OnboardingCaptureSeeder> {
  var _seeded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _seed());
    });
  }

  void _seed() {
    if (!mounted || _seeded) return;
    _seeded = true;
    OnboardingController.saveProfileMutation.reset(ref);
    OnboardingController.completeMutation.reset(ref);
    PhotoUploadController.uploadPhotoMutation.reset(ref);

    final controller = ref.read(onboardingControllerProvider.notifier);
    switch (widget.mode) {
      case _OnboardingCaptureMode.routeDefault:
        // The fixture profile stream does not resolve under the capture
        // runner, so the screen's own entry sync stops before setup; seed
        // the step it lands on for a verified phone with no profile.
        controller.goToStep(OnboardingStep.you);
        break;
      case _OnboardingCaptureMode.savedDraft:
        // Draft resume is covered by the controller tests; this shows the
        // likes step a version-3 draft resumes at.
        _seedLikes(controller);
        controller.goToStep(OnboardingStep.likes);
        break;
      case _OnboardingCaptureMode.about:
        _seedBookingIdentity(controller);
        controller.goToStep(OnboardingStep.about);
        break;
      case _OnboardingCaptureMode.aboutFilled:
        _seedAbout(controller);
        controller.goToStep(OnboardingStep.about);
        break;
      case _OnboardingCaptureMode.likes:
        _seedAbout(controller);
        controller.goToStep(OnboardingStep.likes);
        break;
      case _OnboardingCaptureMode.likesPicked:
        _seedLikes(controller);
        controller.goToStep(OnboardingStep.likes);
        break;
      case _OnboardingCaptureMode.city:
        _seedLikes(controller);
        controller.goToStep(OnboardingStep.city);
        break;
      case _OnboardingCaptureMode.cityLaunchingSoon:
        _seedLikes(controller);
        controller
          ..setCity('in-ka-bengaluru')
          ..goToStep(OnboardingStep.city);
        break;
      case _OnboardingCaptureMode.photos:
        _seedBookingIdentity(controller);
        controller.setGenderInterest(
          gender: Gender.woman,
          interestedInGenders: const [Gender.man],
        );
        controller.goToStep(OnboardingStep.photos);
        break;
      case _OnboardingCaptureMode.photosUploadFailure:
        _seedBookingIdentity(controller);
        controller.setGenderInterest(
          gender: Gender.woman,
          interestedInGenders: const [Gender.man],
        );
        controller.goToStep(OnboardingStep.photos);
        _runAfterNextFrame(_runPhotoUploadFailure);
        break;
      case _OnboardingCaptureMode.prompts:
        // Profile completion opens at prompts once the identity and enough
        // photos are in; the step reads its answers when it first builds.
        _seedPrompts(controller);
        break;
      case _OnboardingCaptureMode.saveProfilePending:
        _seedLikes(controller);
        controller
          ..setCity('in-mh-mumbai')
          ..goToStep(OnboardingStep.city);
        _runAfterNextFrame(
          () => _runPending(OnboardingController.saveProfileMutation),
        );
        break;
      case _OnboardingCaptureMode.saveProfileError:
        _seedLikes(controller);
        controller
          ..setCity('in-mh-mumbai')
          ..goToStep(OnboardingStep.city);
        _runAfterNextFrame(
          () => _runError(
            OnboardingController.saveProfileMutation,
            const NetworkException(
              'capture-onboarding-save-failed',
              'We could not save your profile. Please try again.',
              context: BackendErrorContext(
                service: BackendService.firestore,
                action: 'save onboarding profile',
                resource: 'users',
              ),
            ),
          ),
        );
        break;
      case _OnboardingCaptureMode.completePromptsPending:
        _seedPrompts(controller);
        _runAfterNextFrame(
          () => _runPending(OnboardingController.completeMutation),
        );
        break;
      case _OnboardingCaptureMode.completePromptsError:
        _seedPrompts(controller);
        _runAfterNextFrame(
          () => _runError(
            OnboardingController.completeMutation,
            const NetworkException(
              'capture-onboarding-complete-failed',
              'We could not finish onboarding. Please try again.',
              context: BackendErrorContext(
                service: BackendService.firestore,
                action: 'complete onboarding',
                resource: 'users',
              ),
            ),
          ),
        );
        break;
    }
  }

  void _seedAbout(OnboardingController controller) {
    _seedBookingIdentity(controller);
    controller
      ..setGenderInterest(
        gender: Gender.woman,
        interestedInGenders: const [Gender.man],
      )
      ..setAboutYou('Quiz team captain, slow runner, long suppers.')
      ..setInstagramHandle('neha.example');
  }

  void _seedLikes(OnboardingController controller) {
    _seedAbout(controller);
    controller.setLikes(
      formats: const [SetupFormat.quizzes, SetupFormat.suppers],
      freeTimes: const [SetupFreeTime.weekdayEvenings],
    );
  }

  void _seedPrompts(OnboardingController controller) {
    _seedBookingIdentity(controller);
    controller
      ..setGenderInterest(
        gender: Gender.woman,
        interestedInGenders: const [Gender.man],
      )
      ..setProfilePrompts(widget.profilePrompts)
      ..goToStep(OnboardingStep.prompts);
  }

  void _seedBookingIdentity(OnboardingController controller) {
    controller.setNameDob(
      firstName: 'Neha',
      lastName: 'Kapoor',
      dateOfBirth: DateTime(1996, 4, 12),
      phoneNumber: '9876543210',
      countryCode: '+91',
    );
  }

  void _runAfterNextFrame(VoidCallback callback) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback();
    });
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation, Object error) {
    unawaited(mutation.run(ref, (_) async => throw error).catchError((_) {}));
  }

  void _runPhotoUploadFailure() {
    unawaited(
      PhotoUploadController.uploadPhotoMutation
          .run(ref, (tx) async {
            await tx
                .get(photoUploadControllerProvider.notifier)
                .savePhoto(index: 1, imageBytes: Uint8List(1));
          })
          .catchError((_) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> _driveOnboardingContinueValidation(WidgetTester tester) async {
  await tester.tap(find.byKey(OnboardingFormKeys.next));
  await tester.pump();
}

Future<void> _driveOnboardingSetupError(WidgetTester tester) async {
  await tester.dragUntilVisible(
    find.byType(CatchNotice),
    find.byKey(SetupStepScreen.bodyKey),
    const Offset(0, -240),
  );
  await pumpFeatureUi(tester);
}

Future<void> _driveOnboardingRevealError(WidgetTester tester) async {
  await tester.drag(find.byKey(SetupStepScreen.bodyKey), const Offset(0, -360));
  await pumpFeatureUi(tester);
}

class _AuthCaptureSeeder extends ConsumerStatefulWidget {
  const _AuthCaptureSeeder({required this.mode, required this.child});

  final _AuthCaptureMode mode;
  final Widget child;

  @override
  ConsumerState<_AuthCaptureSeeder> createState() => _AuthCaptureSeederState();
}

class _AuthCaptureSeederState extends ConsumerState<_AuthCaptureSeeder> {
  static const _phoneNumber = '9876543210';
  static const _countryCode = '+91';

  var _seeded = false;
  var _codeStepOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_seed()));
  }

  Future<void> _seed() async {
    if (!mounted || _seeded) return;
    _seeded = true;
    AuthController.sendOtpMutation.reset(ref);
    AuthController.verifyOtpMutation.reset(ref);

    switch (widget.mode) {
      case _AuthCaptureMode.phoneEntry:
      case _AuthCaptureMode.phoneValid:
      case _AuthCaptureMode.countryCodeAustralia:
        ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
        break;
      case _AuthCaptureMode.otpEntry:
      case _AuthCaptureMode.otpPartial:
      case _AuthCaptureMode.resendReady:
        await _seedOtpStep();
        break;
      case _AuthCaptureMode.sendCodePending:
        ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
        _runPending(AuthController.sendOtpMutation);
        break;
      case _AuthCaptureMode.sendCodeError:
        ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
        _runError(
          AuthController.sendOtpMutation,
          const NetworkException(
            'capture-send-code-failed',
            'We could not send the code. Check your connection and try again.',
            context: BackendErrorContext(
              service: BackendService.auth,
              action: 'send verification code',
              resource: 'phone_auth',
            ),
          ),
        );
        break;
      case _AuthCaptureMode.verifyCodePending:
        await _seedOtpStep();
        _runPending(AuthController.verifyOtpMutation);
        break;
      case _AuthCaptureMode.verifyCodeError:
        await _seedOtpStep();
        _runError(
          AuthController.verifyOtpMutation,
          const ValidationException(
            'That code didn’t match. Check it and try again.',
            code: 'invalid-verification-code',
            context: BackendErrorContext(
              service: BackendService.auth,
              action: 'verify sms code',
              resource: 'phone_auth',
            ),
          ),
        );
        break;
      case _AuthCaptureMode.resendPending:
        await _seedOtpStep();
        _runPending(AuthController.sendOtpMutation);
        break;
      case _AuthCaptureMode.resendError:
        await _seedOtpStep();
        _runError(
          AuthController.sendOtpMutation,
          const NetworkException(
            'capture-resend-code-failed',
            'We could not resend the code. Please try again.',
            context: BackendErrorContext(
              service: BackendService.auth,
              action: 'resend verification code',
              resource: 'phone_auth',
            ),
          ),
        );
        break;
    }
  }

  /// The screen clears the code when the code step opens, so a seeded code
  /// needs the step to be open before the screen is.
  Future<void> _seedOtpStep() async {
    await ref
        .read(authControllerProvider.notifier)
        .sendOtp(_phoneNumber, _countryCode);
    if (!mounted) return;
    setState(() => _codeStepOpen = true);
    await _untilFollowed();
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation, Object error) {
    unawaited(mutation.run(ref, (_) async => throw error).catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) =>
      _codeStepOpen || !widget.mode.opensCodeStep
      ? widget.child
      : const SizedBox.expand();
}

Future<void> _driveAuthPhoneValidationError(WidgetTester tester) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(AuthFormKeys.phoneField),
      matching: find.byType(EditableText),
    ),
    '123',
  );
  // Send code waits for a plausible number; the keyboard's done key names
  // the problem under the field.
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

Future<void> _driveAuthCountryPickerOpen(WidgetTester tester) async {
  await tester.tap(find.byType(CatchFieldCountryCodePicker));
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
  expect(find.byType(CatchSearchSheet<String>), findsOneWidget);
}

Future<void> _cleanupAuthCountryPickerOpen(WidgetTester tester) async {
  final sheets = find.byType(CatchSearchSheet<String>).evaluate();
  if (sheets.isEmpty) return;
  Navigator.of(sheets.first).pop();
  await pumpFeatureUi(tester);
}

class _CaptureAuthRepository implements AuthRepository {
  const _CaptureAuthRepository({this.currentUser});

  @override
  final User? currentUser;

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(currentUser);

  @override
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    int? forceResendingToken,
    required void Function(String verificationId, int? resendToken) codeSent,
    required void Function(AppException e) verificationFailed,
    required void Function(PhoneAuthCredential credential)
    verificationCompleted,
  }) async {
    codeSent('capture-verification-id', null);
  }

  @override
  Future<void> signInWithOtp({
    required String verificationId,
    required String smsCode,
  }) async {}

  @override
  Future<void> signInWithCredential(AuthCredential credential) async {}

  @override
  Future<void> signOut() async {}
}

class _CaptureAuthUser extends Fake implements User {
  _CaptureAuthUser({required this.uid, required this.phoneNumber});

  @override
  final String uid;

  @override
  final String? phoneNumber;
}

class _CaptureOnboardingDraftRepository implements OnboardingDraftRepository {
  _CaptureOnboardingDraftRepository([this._draft]);

  OnboardingDraft? _draft;

  @override
  Future<OnboardingDraft?> fetchDraft({required String uid}) async => _draft;

  @override
  Future<void> saveDraft({
    required String uid,
    required OnboardingDraft draft,
  }) async {
    _draft = draft;
  }

  @override
  Future<void> deleteDraft({required String uid}) async {
    _draft = null;
  }
}

/// Answers the application's first page and opens the second.
Future<void> _driveLaunchAccessSecondPage(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(LaunchAccessApplicationScreen)),
  );
  container.read(launchAccessControllerProvider.notifier)
    ..setCity('in-mh-mumbai')
    ..setEventTypes({LaunchAccessEventType.coffee, LaunchAccessEventType.food})
    ..setAvailabilityWindows({LaunchAccessAvailabilityWindow.weekdayEvenings});
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
  await tester.tap(find.text('Next'));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

class _LaunchAccessSubmitPendingCapture extends ConsumerStatefulWidget {
  const _LaunchAccessSubmitPendingCapture({required this.child});

  final Widget child;

  @override
  ConsumerState<_LaunchAccessSubmitPendingCapture> createState() =>
      _LaunchAccessSubmitPendingCaptureState();
}

class _LaunchAccessSubmitPendingCaptureState
    extends ConsumerState<_LaunchAccessSubmitPendingCapture> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      LaunchAccessController.submitMutation.reset(ref);
      // The form follows this only once it has loaded; until then nothing
      // else would keep it.
      ref.listenManual(LaunchAccessController.submitMutation, (_, _) {});
      final completer = Completer<void>();
      unawaited(
        LaunchAccessController.submitMutation.run(ref, (_) => completer.future),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Marketing captures by catalog id. Each is built only when requested, so a
/// marketing render never evaluates another capture's fixtures.
final marketingScreenCaptures = <String, ScreenCaptureEntry Function()>{
  'member_event_discovery': () => memberEventDiscoveryCapture,
  'guest_after_event': () => guestAfterEventCapture,
  'event_success_companion_first_hello_assigned': () =>
      eventSuccessCompanionFirstHelloAssignedCapture,
  'guest_book_sheet': () => guestBookSheetCapture,
  'guest_follow_host': () => guestFollowHostCapture,
  'guest_follow_host_followers_fragment': () =>
      guestFollowHostFollowersFragmentCapture,
  'guest_follow_host_follow_fragment': () =>
      guestFollowHostFollowFragmentCapture,
  'guest_group_chat': () => guestGroupChatCapture,
  'guest_reminder': () => guestReminderCapture,
  'guest_checked_in_quiz': () => guestCheckedInQuizCapture,
  'event_success_companion_micro_pod_assignment': () =>
      eventSuccessCompanionMicroPodAssignmentCapture,
  'match_chat_context': () => matchChatContextCapture,
};

final screenCaptureCatalog = <ScreenCaptureEntry>[
  ...youFormsCaptures,
  ...youActivityCaptures,
  ScreenCaptureEntry(
    id: 'profile_self',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_profilePortraitAssetImage],
    providerOverrides: [
      watchUserProfileProvider.overrideWith(
        (ref) => Stream.value(
          ProfileSurfaceFixtures.viewer.copyWith(
            uid: _publicProfileReferenceProfile.uid,
          ),
        ),
      ),
      watchPublicProfileProvider(
        _publicProfileReferenceProfile.uid,
      ).overrideWith((ref) => Stream.value(_publicProfileReferenceProfile)),
    ],
    builder: (context) => _publicProfileCapture(
      uid: _publicProfileReferenceProfile.uid,
      initialProfile: _publicProfileReferenceProfile,
    ),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_loading',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileProviderOverrides(
      profileStream: _captureLoadingStream<UserProfile?>(),
    ),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_error',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileProviderOverrides(
      profileStream: _captureErrorStream<UserProfile?>(
        'Capture profile failed',
      ),
    ),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_offline',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileProviderOverrides(
      profileStream: Stream<UserProfile?>.error(
        ProfileSurfaceFixtures.offlineException(action: 'load profile'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_unavailable',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileProviderOverrides(
      // One that can be read again: the runner rebuilds the screen.
      profileStream: Stream.multi((reads) => reads.add(null)),
    ),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_you',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_profilePortraitAssetImage],
    providerOverrides: _selfProfileProviderOverrides(
      profile: _profileSelfReferenceProfile,
    ),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_edit_tab',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_profilePortraitAssetImage],
    providerOverrides: _selfProfileProviderOverrides(
      profile: _profileSelfReferenceProfile,
    ),
    builder: (context) => _selfProfileEditCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_photo_upload_pending',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileProviderOverrides(
      uploadLoadingIndices: const <int>{1},
    ),
    builder: (context) => _selfProfileEditCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_photo_upload_error',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileUploadFailureProviderOverrides(),
    builder: (context) => const _SelfProfileUploadFailureCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_inline_save_pending',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _editableSelfProfileProviderOverrides(
      _profileInlineSavePendingRepository,
    ),
    builder: (context) => _selfProfileEditCapture(),
    drive: _driveProfileInlineSavePending,
    cleanup: _cleanupProfileInlineSavePending,
  ),
  ScreenCaptureEntry(
    id: 'profile_self_inline_save_error',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _editableSelfProfileProviderOverrides(
      _profileInlineSaveErrorRepository,
    ),
    builder: (context) => _selfProfileEditCapture(),
    drive: _driveProfileInlineSaveError,
  ),
  ScreenCaptureEntry(
    id: 'profile_self_text_scale_2',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _selfProfileProviderOverrides(),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_reduced_motion',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _selfProfileProviderOverrides(),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'profile_self_light_dark',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _selfProfileProviderOverrides(),
    builder: (context) => _selfProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_phone_entry',
    routeIds: const <String>['authScreen', 'startScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_phone_valid',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(mode: _AuthCaptureMode.phoneValid),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_phone_validation_error',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    drive: _driveAuthPhoneValidationError,
    builder: (context) => const _AuthCapture(),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_send_code_pending',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.sendCodePending),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_otp_partial',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(mode: _AuthCaptureMode.otpPartial),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_resend_ready',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.resendReady),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_verify_code_error',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.verifyCodeError),
  ),
  ScreenCaptureEntry(
    id: 'auth_app_phone_text_scale_2',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    textScale: 2,
    builder: (context) => const _AuthCapture(),
  ),
  ScreenCaptureEntry(
    id: 'auth_otp_entry',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(mode: _AuthCaptureMode.otpEntry),
  ),
  ScreenCaptureEntry(
    id: 'auth_country_picker_open',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(),
    includeOverlays: true,
    drive: _driveAuthCountryPickerOpen,
    cleanup: _cleanupAuthCountryPickerOpen,
  ),
  ScreenCaptureEntry(
    id: 'auth_country_code_australia',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authAustraliaProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.countryCodeAustralia),
  ),
  ScreenCaptureEntry(
    id: 'auth_send_code_error',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.sendCodeError),
  ),
  ScreenCaptureEntry(
    id: 'auth_verify_code_pending',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.verifyCodePending),
  ),
  ScreenCaptureEntry(
    id: 'auth_resend_pending',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.resendPending),
  ),
  ScreenCaptureEntry(
    id: 'auth_resend_error',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) =>
        const _AuthCapture(mode: _AuthCaptureMode.resendError),
  ),
  ScreenCaptureEntry(
    id: 'auth_otp_text_scale_2',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(mode: _AuthCaptureMode.otpEntry),
  ),
  ScreenCaptureEntry(
    id: 'auth_otp_reduced_motion',
    routeIds: const <String>['authScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _authProviderOverrides,
    precache: _authCountryFlags,
    builder: (context) => const _AuthCapture(mode: _AuthCaptureMode.otpEntry),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_welcome',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(uid: null),
    builder: (context) => const OnboardingScreen(),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_you',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) => const _OnboardingCapture(),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_you_validation_error',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) => const _OnboardingCapture(),
    drive: _driveOnboardingContinueValidation,
    // The form's own timer ends before the test does.
    cleanup: (tester) => pumpFeatureUiFor(tester, const Duration(seconds: 5)),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_you_expanded',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) => const _OnboardingCapture(),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_about',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.about),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_about_filled',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.aboutFilled),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_about_medium',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.auditMedium,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.aboutFilled),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_likes',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.likes),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_likes_picked',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.likesPicked),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_likes_medium',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.auditMedium,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.likesPicked),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_likes_expanded',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.likesPicked),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_city',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.city),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_city_launching_soon',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.cityLaunchingSoon,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_city_expanded',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.city),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_gate',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileNoPhotos,
    ),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photos,
      profileCompletionOnly: true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_for_review',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileNoPhotos,
    ),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photos,
      profileCompletionOnly: true,
      completionReason: ProfileCompletionReason.review,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_one_photo_disabled',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileOnePhoto,
    ),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photos,
      profileCompletionOnly: true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_count_met',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileReadyPhotos,
    ),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photos,
      profileCompletionOnly: true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_upload_pending',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileOnePhoto,
      uploadLoadingIndices: <int>{1},
    ),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photos,
      profileCompletionOnly: true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_upload_failure',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingUploadFailureProviderOverrides(),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photosUploadFailure,
      profileCompletionOnly: true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_empty',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileNoPrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.prompts,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfileNoPrompts.profilePrompts,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_partial',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfilePartialPrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.prompts,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfilePartialPrompts.profilePrompts,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_complete',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileCompletePrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.prompts,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfileCompletePrompts.profilePrompts,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_long_answer',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileLongPrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.prompts,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfileLongPrompts.profilePrompts,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_save_profile_pending',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.saveProfilePending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_save_profile_error',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.saveProfileError),
    drive: _driveOnboardingSetupError,
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_complete_pending',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileCompletePrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.completePromptsPending,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfileCompletePrompts.profilePrompts,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_complete_error',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileCompletePrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.completePromptsError,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfileCompletePrompts.profilePrompts,
    ),
    drive: _driveOnboardingRevealError,
  ),
  ScreenCaptureEntry(
    id: 'onboarding_saved_draft',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _onboardingProviderOverrides(
      draft: _onboardingCaptureDraft,
    ),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.savedDraft),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_you_text_scale_2',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) => const _OnboardingCapture(),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_likes_text_scale_2',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.likesPicked),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_photos_text_scale_2',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileOnePhoto,
    ),
    builder: (context) => const _OnboardingCapture(
      mode: _OnboardingCaptureMode.photos,
      profileCompletionOnly: true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_prompts_text_scale_2',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _onboardingProviderOverrides(
      profile: _onboardingCaptureProfileLongPrompts,
    ),
    builder: (context) => _OnboardingCapture(
      mode: _OnboardingCaptureMode.prompts,
      profileCompletionOnly: true,
      profilePrompts: _onboardingCaptureProfileLongPrompts.profilePrompts,
    ),
  ),
  ScreenCaptureEntry(
    id: 'onboarding_setup_about_reduced_motion',
    routeIds: const <String>['onboardingScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _onboardingProviderOverrides(),
    builder: (context) =>
        const _OnboardingCapture(mode: _OnboardingCaptureMode.aboutFilled),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_member',
    routeIds: const <String>[
      'eventDetailScreen',
      'calendarEventDetailScreen',
      'savedEventDetailScreen',
      'dashboardEventDetailScreen',
    ],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_photo',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[
      AssetImage('assets/fixtures/event_social_run.jpg'),
    ],
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailPhotoEvent,
      viewModel: AsyncData(
        _eventDetailCaptureViewModel(
          event: _eventDetailPhotoEvent,
          isSaved: false,
        ),
      ),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailPhotoEvent.organizerId,
      eventId: _eventDetailPhotoEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_check_in',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ..._eventDetailCaptureProviderOverrides(
        viewerParticipation: _eventDetailSignedUpParticipation,
        includeCompanionPlan: true,
      ),
      appClockProvider.overrideWithValue(
        AppClock.custom(() => DateTime(2030, 6, 12, 6, 55)),
      ),
    ],
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_loading',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: const AsyncLoading<EventDetailViewModel?>(),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_not_found',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: const AsyncData<EventDetailViewModel?>(null),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_error',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: AsyncError<EventDetailViewModel?>(
        StateError('Capture event detail load failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_guest',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: AsyncData(
        _eventDetailCaptureViewModel(isAuthenticated: false, isSaved: false),
      ),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_host_app',
    routeIds: const <String>['hostAppEventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: AsyncData(
        _eventDetailCaptureViewModel(
          userProfile: _eventDetailHostUser,
          isHost: true,
          isSaved: false,
        ),
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: EventDetailScreen(
        enableMapNetworkTiles: false,
        organizerId: _eventDetailEvent.organizerId,
        eventId: _eventDetailEvent.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_offline',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: AsyncError<EventDetailViewModel?>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_text_scale_2',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_reduced_motion',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_signed_up',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewerParticipation: _eventDetailSignedUpParticipation,
      includeCompanionPlan: true,
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailEvent.organizerId,
      eventId: _eventDetailEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_ticket',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [eventTicketCodeCapture],
    builder: (context) => EventJoinedCelebrationScreen(
      event: _eventDetailEvent,
      organizerName: 'Bandra Dawn Club',
      guestName: 'Rohan',
      onViewEvent: () {},
      onBackHome: () {},
      onAddToCalendar: () {},
      onInviteFriend: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_pending',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => const _EventDetailBookingMutationCapture(
      mode: _EventDetailBookingMutationCaptureMode.bookPending,
    ),
    drive: _driveEventDetailBookingMutation,
    cleanup: _cleanupEventDetailBookingMutationPending,
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_success_snackbar',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => const _EventDetailBookingMutationCapture(
      mode: _EventDetailBookingMutationCaptureMode.bookSuccess,
    ),
    drive: _driveEventDetailBookingMutation,
    cleanup: _cleanupEventDetailBookingMutationState,
  ),
  ScreenCaptureEntry(
    id: 'event_detail_payment_method_sheet',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => const _EventPaymentMethodSheetCapture(),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_failure',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => const _EventDetailBookingMutationCapture(
      mode: _EventDetailBookingMutationCaptureMode.bookError,
    ),
    drive: _driveEventDetailBookingMutation,
    cleanup: _cleanupEventDetailBookingMutationState,
  ),
  ScreenCaptureEntry(
    id: 'event_detail_cancel_pending',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewerParticipation: _eventDetailSignedUpParticipation,
    ),
    builder: (context) => const _EventDetailBookingMutationCapture(
      mode: _EventDetailBookingMutationCaptureMode.cancelPending,
    ),
    includeOverlays: true,
    drive: _driveEventDetailCancelMutation,
    cleanup: _cleanupEventDetailBookingMutationPending,
  ),
  ScreenCaptureEntry(
    id: 'event_detail_cancel_success_snackbar',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewerParticipation: _eventDetailSignedUpParticipation,
    ),
    builder: (context) => const _EventDetailBookingMutationCapture(
      mode: _EventDetailBookingMutationCaptureMode.cancelSuccess,
    ),
    drive: _driveEventDetailBookingMutation,
    cleanup: _cleanupEventDetailBookingMutationState,
  ),
  ScreenCaptureEntry(
    id: 'event_detail_cancel_failure',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewerParticipation: _eventDetailSignedUpParticipation,
    ),
    builder: (context) => const _EventDetailBookingMutationCapture(
      mode: _EventDetailBookingMutationCaptureMode.cancelError,
    ),
    includeOverlays: true,
    drive: _driveEventDetailCancelMutation,
    cleanup: _cleanupEventDetailBookingMutationState,
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_waitlist',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailWaitlistEvent,
      viewerParticipation: _eventDetailWaitlistedParticipation,
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailWaitlistEvent.organizerId,
      eventId: _eventDetailWaitlistEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_waitlist_offer',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailWaitlistOfferEvent,
      viewerParticipation: _eventDetailWaitlistOfferParticipation,
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailWaitlistOfferEvent.organizerId,
      eventId: _eventDetailWaitlistOfferEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_full',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailFullEvent,
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailFullEvent.organizerId,
      eventId: _eventDetailFullEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_attended',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailAttendedEvent,
      viewerParticipation: _eventDetailAttendedParticipation,
      viewModel: AsyncData(
        _eventDetailCaptureViewModel(
          event: _eventDetailAttendedEvent,
          participation: _eventDetailAttendedParticipation,
          userProfile: buildSocialReadyUser(uid: _eventDetailUser.uid),
        ),
      ),
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailAttendedEvent.organizerId,
      eventId: _eventDetailAttendedEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_past',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailPastEvent,
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailPastEvent.organizerId,
      eventId: _eventDetailPastEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_detail_booking_cancelled',
    routeIds: const <String>['eventDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailCancelledEvent,
    ),
    builder: (context) => EventDetailScreen(
      enableMapNetworkTiles: false,
      organizerId: _eventDetailCancelledEvent.organizerId,
      eventId: _eventDetailCancelledEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_loading',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      signedUpEventsStream: _captureLoadingStream<List<Event>>(),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_profile_error',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      profileStream: _captureErrorStream<UserProfile?>(
        'Capture dashboard profile failed',
      ),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_offline',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      profileStream: Stream<UserProfile?>.error(
        _dashboardOfflineException(action: 'load dashboard'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_memberships_error',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      membershipsStream: _captureErrorStream<List<OrganizerFollow>>(
        'Capture dashboard memberships failed',
      ),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_booked_events_error',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      signedUpEventsStream: _captureErrorStream<List<Event>>(
        'Capture dashboard booked events failed',
      ),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_empty_start',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      memberships: const [],
      signedUpEvents: const [],
      // A first-run account has attended nothing, so nothing awaits review.
      attendedEvents: const AsyncData<List<Event>>([]),
      recommendations:
          const AsyncData<List<ExploreEventRecommendationCandidate>>([]),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_recommendations_loading',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      recommendations:
          const AsyncLoading<List<ExploreEventRecommendationCandidate>>(),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_recommendations_error',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      recommendations: AsyncError<List<ExploreEventRecommendationCandidate>>(
        StateError('Capture dashboard recommendations failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_self_check_in',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      signedUpEvents: [_dashboardCheckInEvent],
      attendedEvents: const AsyncData<List<Event>>([]),
      recommendations:
          const AsyncData<List<ExploreEventRecommendationCandidate>>([]),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_self_check_in_pending',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      signedUpEvents: [_dashboardCheckInEvent],
      attendedEvents: const AsyncData<List<Event>>([]),
      recommendations:
          const AsyncData<List<ExploreEventRecommendationCandidate>>([]),
    ),
    builder: (context) => const _DashboardCheckInMutationCapture(
      mode: _DashboardCheckInMutationMode.pending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_self_check_in_error',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      signedUpEvents: [_dashboardCheckInEvent],
      attendedEvents: const AsyncData<List<Event>>([]),
      recommendations:
          const AsyncData<List<ExploreEventRecommendationCandidate>>([]),
    ),
    builder: (context) => const _DashboardCheckInMutationCapture(
      mode: _DashboardCheckInMutationMode.error,
    ),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_after_event_focus',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _dashboardProviderOverrides(
      attendedEvents: AsyncData([_dashboardAfterEventFocusEvent]),
      reviews: const AsyncData<List<Review>>([]),
      recommendations:
          const AsyncData<List<ExploreEventRecommendationCandidate>>([]),
    ),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_text_scale_2',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _dashboardProviderOverrides(),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'dashboard_home_reduced_motion',
    routeIds: const <String>['dashboardScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _dashboardProviderOverrides(),
    builder: (context) => const DashboardScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_clubs_preview_tab',
    routeIds: const <String>['hostOrganizersScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      uid: _organizerDetailOrganizer.ownerOrPrimaryHostUserId,
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: _organizerDetailOrganizer.ownerOrPrimaryHostUserId ?? 'host-mira',
      ),
      viewModel: AsyncData(
        _organizerDetailViewModel(
          uid: _organizerDetailOrganizer.ownerOrPrimaryHostUserId,
          isHost: true,
        ),
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: _organizerDetailScreenCapture(),
    ),
  ),
  _organizerPageCapture(id: 'organizer_page_photo'),
  _organizerPageCapture(id: 'organizer_page_following', follows: true),
  _organizerPageCapture(id: 'organizer_page_no_photo', photos: false),
  _organizerPageCapture(id: 'organizer_page_quiet', events: false),
  _organizerPageCapture(
    id: 'organizer_page_new',
    photos: false,
    events: false,
    reviews: false,
  ),
  _organizerPageCapture(
    id: 'organizer_page_unclaimed',
    photos: false,
    reviews: false,
    claimed: false,
  ),
  _organizerPageCapture(id: 'organizer_page_large_text', textScale: 1.3),
  _organizerPageCapture(
    id: 'organizer_page_small',
    textScale: 1.3,
    device: const CaptureDevice(id: 'review-small', size: Size(320, 2000)),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_member',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: captureViewerUid,
      ),
      viewModel: AsyncData(_organizerDetailViewModel()),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_visitor',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      viewModel: AsyncData(_organizerDetailViewModel(isMember: false)),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_guest',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      uid: null,
      viewModel: AsyncData(
        _organizerDetailViewModel(
          uid: null,
          isMember: false,
          isAuthenticated: false,
          includeUserProfile: false,
        ),
      ),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_host_public',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      uid: _organizerDetailOrganizer.ownerOrPrimaryHostUserId,
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: _organizerDetailOrganizer.ownerOrPrimaryHostUserId ?? 'host-mira',
      ),
      viewModel: AsyncData(
        _organizerDetailViewModel(
          uid: _organizerDetailOrganizer.ownerOrPrimaryHostUserId,
          isHost: true,
        ),
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: _organizerDetailScreenCapture(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_loading',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      viewModel: const AsyncLoading<OrganizerDetailViewModel?>(),
    ),
    builder: (context) =>
        _organizerDetailScreenCapture(includeInitialOrganizer: false),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_initial_loading',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: captureViewerUid,
      ),
      viewModel: const AsyncLoading<OrganizerDetailViewModel?>(),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_empty_schedule',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: captureViewerUid,
      ),
      viewModel: AsyncData(
        _organizerDetailViewModel(upcomingEvents: const <Event>[]),
      ),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_public',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_initial_loading',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      viewModel: const AsyncLoading<OrganizerDetailViewModel?>(),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_loading',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      viewModel: const AsyncLoading<OrganizerDetailViewModel?>(),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_error',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      viewModel: AsyncError<OrganizerDetailViewModel?>(
        StateError('Capture host club detail failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_offline',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      viewModel: AsyncError<OrganizerDetailViewModel?>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_not_found',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      viewModel: const AsyncData<OrganizerDetailViewModel?>(null),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_signed_out',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      uid: null,
      viewModel: AsyncData<OrganizerDetailViewModel?>(
        _hostOrganizerDetailViewModel(uid: null, isHost: false),
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_non_host_preview',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      uid: 'design-host-non-team',
      viewModel: AsyncData<OrganizerDetailViewModel?>(
        _hostOrganizerDetailViewModel(
          uid: 'design-host-non-team',
          isHost: false,
        ),
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_empty_schedule',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(
      viewModel: AsyncData<OrganizerDetailViewModel?>(
        _hostOrganizerDetailViewModel(upcomingEvents: const <Event>[]),
      ),
    ),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_text_scale_2',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_reduced_motion',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_club_detail_light_dark',
    routeIds: const <String>['hostOrganizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_organizerHeroPortraitAssetImage],
    providerOverrides: _hostOrganizerDetailProviderOverrides(),
    builder: (context) => AppRoleCapture(
      role: AppRole.host,
      child: OrganizerDetailScreen(
        organizerId: _hostOrganizerDetailReferenceOrganizer.id,
        initialOrganizer: _hostOrganizerDetailReferenceOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_missing',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      viewModel: const AsyncData<OrganizerDetailViewModel?>(null),
    ),
    builder: (context) =>
        _organizerDetailScreenCapture(includeInitialOrganizer: false),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_error',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      viewModel: AsyncError<OrganizerDetailViewModel?>(
        StateError('Capture club detail load failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        _organizerDetailScreenCapture(includeInitialOrganizer: false),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_join_pending',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailFollowOverrides(_HeldFollowRepository()),
    builder: (context) => _organizerDetailScreenCapture(),
    drive: _pressFollow,
  ),
  ScreenCaptureEntry(
    id: 'club_detail_mutation_error',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailFollowOverrides(
      organizer_test.FakeOrganizersRepository()
        ..joinError = StateError('Could not join this club.'),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
    drive: _pressFollow,
  ),
  ScreenCaptureEntry(
    id: 'club_detail_offline',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _organizerDetailProviderOverrides(
      viewModel: AsyncError<OrganizerDetailViewModel?>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        _organizerDetailScreenCapture(includeInitialOrganizer: false),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_text_scale_2',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _organizerDetailProviderOverrides(
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: captureViewerUid,
      ),
      viewModel: AsyncData(_organizerDetailViewModel()),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'club_detail_reduced_motion',
    routeIds: const <String>['organizerDetailScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _organizerDetailProviderOverrides(
      membership: _captureMembership(
        organizerId: _organizerDetailOrganizer.id,
        uid: captureViewerUid,
      ),
      viewModel: AsyncData(_organizerDetailViewModel()),
    ),
    builder: (context) => _organizerDetailScreenCapture(),
  ),
  ScreenCaptureEntry(
    id: 'calendar_planned_events',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_uid_missing',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(
      uid: const AsyncData<String?>(null),
    ),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_loading',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(
      signedUpEvents: const AsyncLoading<List<Event>>(),
    ),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_events_error',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(
      signedUpEvents: AsyncError<List<Event>>(
        StateError('Capture Calendar events failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_empty',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(
      signedUpEvents: const AsyncData<List<Event>>([]),
      savedEvents: const AsyncData<List<Event>>([]),
    ),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_club_names_loading',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(
      organizerNames: const AsyncLoading<Map<String, String>>(),
    ),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_club_names_error',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(
      organizerNames: AsyncError<Map<String, String>>(
        StateError('Capture Calendar club names failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_expanded_month',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(),
    builder: (context) =>
        CalendarScreen(referenceNow: _captureNow, initialExpanded: true),
  ),
  ScreenCaptureEntry(
    id: 'calendar_selected_day',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(),
    builder: (context) => CalendarScreen(
      referenceNow: _captureNow,
      initialSelectedDate: _dashboardSavedEvents.first.startTime,
    ),
  ),
  ScreenCaptureEntry(
    id: 'calendar_text_scale_2',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _calendarProviderOverrides(),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_reduced_motion',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _calendarProviderOverrides(),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'calendar_light_dark',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _calendarProviderOverrides(),
    builder: (context) => CalendarScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_list',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_uid_missing',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      uid: const AsyncData<String?>(null),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_loading',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      savedEvents: const AsyncLoading<List<Event>>(),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_error',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      savedEvents: AsyncError<List<Event>>(
        StateError('Capture Saved Events stream failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_empty',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      savedEvents: const AsyncData<List<Event>>([]),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_club_names_loading',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      organizerNames: const AsyncLoading<Map<String, String>>(),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_club_names_error',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      organizerNames: AsyncError<Map<String, String>>(
        StateError('Capture Saved Events club names failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_past_only',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(
      savedEvents: AsyncData<List<Event>>(_savedEventsPastOnlyEvents),
    ),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_text_scale_2',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _savedEventsProviderOverrides(),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'saved_events_light_dark',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _savedEventsProviderOverrides(),
    builder: (context) => SavedEventsScreen(referenceNow: _captureNow),
  ),
  ScreenCaptureEntry(
    id: 'filters_preferences',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'filters_loading',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(
      profileStream: ProfileSurfaceFixtures.loadingStream<UserProfile?>(),
    ),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'filters_profile_error',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(
      profileStream: ProfileSurfaceFixtures.errorStream<UserProfile?>(
        'Filters profile failed',
      ),
    ),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'filters_missing_profile',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(
      profileStream: Stream<UserProfile?>.value(null),
    ),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'filters_dirty_edit',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(),
    builder: (context) => const FiltersScreen(),
    drive: _driveFiltersEdit,
  ),
  ScreenCaptureEntry(
    id: 'filters_reset_restored',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(),
    builder: (context) => const FiltersScreen(),
    drive: _driveFiltersReset,
  ),
  ScreenCaptureEntry(
    id: 'filters_save_pending',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(
      // Never answers, so the save stays under way.
      saves: _CaptureEditableProfileRepository(profile: _filtersCaptureProfile)
        ..holdNextUpdate(),
    ),
    builder: (context) => const FiltersScreen(),
    drive: _driveFiltersSave,
  ),
  ScreenCaptureEntry(
    id: 'filters_save_error',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(
      saves: _CaptureEditableProfileRepository(
        profile: _filtersCaptureProfile,
        updateError: StateError('Filter save failed'),
      ),
    ),
    builder: (context) => const FiltersScreen(),
    drive: _driveFiltersSave,
  ),
  ScreenCaptureEntry(
    id: 'filters_text_scale_2',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _filtersProviderOverrides(),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'filters_reduced_motion',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _filtersProviderOverrides(),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'filters_light_dark',
    routeIds: const <String>['filtersScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _filtersProviderOverrides(),
    builder: (context) => const FiltersScreen(),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_loading',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: const AsyncLoading<EventDetailViewModel?>(),
    ),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_error',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: AsyncError<EventDetailViewModel?>(
        StateError('Capture event location map load failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_not_found',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      viewModel: const AsyncData<EventDetailViewModel?>(null),
    ),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_no_coordinate',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventDetailCaptureProviderOverrides(
      event: _eventDetailNoCoordinateEvent,
    ),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailNoCoordinateEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_directions_pending',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      ..._eventDetailCaptureProviderOverrides(),
      externalUrlLauncherProvider.overrideWithValue(
        _capturePendingExternalLauncher,
      ),
    ],
    drive: _driveEventLocationDirections,
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_directions_failure',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    includeOverlays: true,
    providerOverrides: [
      ..._eventDetailCaptureProviderOverrides(),
      externalUrlLauncherProvider.overrideWithValue(
        _captureFailedExternalLauncher,
      ),
    ],
    drive: _driveEventLocationDirections,
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_text_scale_2',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_location_map_reduced_motion',
    routeIds: const <String>['eventLocationMapScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _eventDetailCaptureProviderOverrides(),
    builder: (context) => EventLocationMapRouteScreen(
      eventId: _eventDetailEvent.id,
      enableNetworkTiles: false,
    ),
  ),
  memberEventDiscoveryCapture,
  // Explore for a signed-out guest inside the tab shell, with the shell
  // anchored Continue with phone dock below it.
  ScreenCaptureEntry(
    id: 'explore_signed_out_shell',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: memberEventDiscoveryCapture.providerOverrides,
    builder: (context) => CatchAppShell.withoutNavigation(
      dock: CatchDock(primary: guestAuthCtaAction(context)),
      child: const ExploreScreen(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_cover_contrast_floor',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewPhone,
    precache: const <ImageProvider<Object>>[
      AssetImage('assets/fixtures/event_social_run.jpg'),
    ],
    // The covers Explore shows: badges over the palest sky in the fixture
    // photos, and a title on the palest format colour.
    builder: (context) => const CatchRoot(
      child: CatchScreen(
        body: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CatchSpacing.s5,
            children: [
              CatchEventCard(
                variant: CatchEventCardVariant.cover,
                format: CatchFormat.run,
                formatLabel: 'Social run',
                title: 'Thursday Evening Run',
                when: 'Thu 7:30 PM',
                flag: 'Few left',
                place: 'Carter Road promenade',
                price: 'Free',
                imageUrl: 'assets/fixtures/event_social_run.jpg',
              ),
              CatchEventCard(
                variant: CatchEventCardVariant.cover,
                format: CatchFormat.games,
                formatLabel: 'Trivia',
                title: 'Tuesday Trivia Night',
                when: 'Tue 8:00 PM',
                flag: 'Few left',
                place: 'Harbour Room',
                price: '₹500',
              ),
            ],
          ),
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_joined_clubs',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      joinedOrganizerIds: {memberDiscoveryOrganizers.first.id},
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_for_you',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(forYou: _exploreForYouPicks),
    drive: _driveExploreToForYou,
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_cross_paths_person',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      crossPathsSuggestions: [_exploreCrossPathsSuggestion],
    ),
    drive: _driveExploreToCrossPaths,
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_cross_paths_profile_preview',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    builder: (context) => Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: CrossPathsProfilePreviewSheet(
          suggestion: _exploreCrossPathsSuggestion,
          event: memberDiscoveryItems[2].event,
          onEventSelected: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_loading',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      sourceOrganizers: const AsyncLoading<List<Organizer>>(),
      viewModel: const AsyncLoading<ExploreViewModel>(),
      feed: const AsyncLoading<ExploreFeedViewModel>(),
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_club_source_error',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      sourceOrganizers: AsyncError<List<Organizer>>(
        StateError('Capture Explore clubs failed'),
        StackTrace.empty,
      ),
      viewModel: AsyncError<ExploreViewModel>(
        StateError('Capture Explore clubs failed'),
        StackTrace.empty,
      ),
      feed: const AsyncLoading<ExploreFeedViewModel>(),
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_feed_error',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      feed: AsyncError<ExploreFeedViewModel>(
        StateError('Capture Explore feed failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_empty_city',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      sourceOrganizers: const AsyncData<List<Organizer>>([]),
      viewModel: const AsyncData(
        ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
      ),
      feed: const AsyncData(ExploreFeedViewModel(items: [])),
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_no_search_results',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      viewModel: const AsyncData(
        ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
      ),
      feed: const AsyncData(ExploreFeedViewModel(items: [])),
    ),
    builder: (context) =>
        _exploreCapture(searchQuery: 'supperclub marathoners worli'),
  ),
  ScreenCaptureEntry(
    id: 'explore_no_filter_results',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      viewModel: const AsyncData(
        ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
      ),
      feed: const AsyncData(ExploreFeedViewModel(items: [])),
    ),
    builder: (context) => _exploreCapture(
      seedFilters: const _ExploreCaptureFilterSeed(
        time: ExploreTimeFilter.nextWeek,
        format: CatchFormat.courts,
        distance: ExploreDistanceFilter.tenKm,
        activity: ActivityKind.padel,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_offline',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      sourceOrganizers: AsyncError<List<Organizer>>(
        _exploreOfflineException(action: 'load source clubs'),
        StackTrace.empty,
      ),
      viewModel: AsyncError<ExploreViewModel>(
        _exploreOfflineException(action: 'load Explore'),
        StackTrace.empty,
      ),
      feed: AsyncError<ExploreFeedViewModel>(
        _exploreOfflineException(action: 'load Explore events'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_search_query',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreMatchingProviderOverrides('pickleball'),
    builder: (context) => _exploreCapture(searchQuery: 'pickleball'),
  ),
  ScreenCaptureEntry(
    id: 'explore_filters_active',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreMatchingProviderOverrides('pickleball'),
    builder: (context) => _exploreCapture(
      seedFilters: const _ExploreCaptureFilterSeed(
        time: ExploreTimeFilter.nextWeek,
        distance: ExploreDistanceFilter.fiveKm,
        activity: ActivityKind.pickleball,
        highRatedOnly: true,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_filter_sheet',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    includeOverlays: true,
    providerOverrides: _exploreProviderOverrides(),
    drive: _driveExploreToFilters,
    builder: (context) => _exploreCapture(
      seedFilters: const _ExploreCaptureFilterSeed(
        distance: ExploreDistanceFilter.fiveKm,
        highRatedOnly: true,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'cross_paths_invitation',
    routeIds: const <String>['crossPathsInvitationScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWith((ref) => Stream.value(captureViewerUid)),
      watchCrossPathsInvitationProvider(
        _crossPathsInvitation.id,
      ).overrideWith((ref) => Stream.value(_crossPathsInvitation)),
      watchPublicProfileProvider(_crossPathsInvitation.senderUid).overrideWith(
        (ref) => Stream.value(_exploreCrossPathsSuggestion.profile),
      ),
      watchEventProvider(
        _crossPathsInvitation.eventId,
      ).overrideWith((ref) => Stream.value(memberDiscoveryEvents[2])),
    ],
    builder: (context) =>
        CrossPathsInvitationScreen(invitationId: _crossPathsInvitation.id),
  ),
  ScreenCaptureEntry(
    id: 'explore_unclaimed_host_projection',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(
      sourceOrganizers: AsyncData<List<Organizer>>([
        _unclaimedDiscoveryOrganizer,
      ]),
      viewModel: AsyncData(
        ExploreViewModel.partition(
          organizers: [_unclaimedDiscoveryOrganizer],
          joinedOrganizerIds: const <String>{},
        ),
      ),
      feed: AsyncData(ExploreFeedViewModel(items: _unclaimedDiscoveryItems)),
    ),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_text_scale_2',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_reduced_motion',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_medium',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.auditMedium,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_expanded',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(),
  ),
  ScreenCaptureEntry(
    id: 'explore_launching_city',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(
      city: const CityData(
        name: 'pune',
        label: 'Pune',
        latitude: 18.5204,
        longitude: 73.8567,
        lifecycle: 'waitlist',
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_map_expanded',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(
      child: ExploreMapScreen(
        enableNetworkTiles: false,
        initialSelectedEventId: memberDiscoveryEvents.first.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_map',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      deviceLocationProvider.overrideWith(CaptureDeviceLocation.new),
      exploreFeedViewModelProvider.overrideWithValue(
        AsyncData(ExploreFeedViewModel(items: memberDiscoveryItems)),
      ),
    ],
    builder: (context) => const ExploreMapScreen(enableNetworkTiles: false),
  ),
  ScreenCaptureEntry(
    id: 'explore_map_selected_pin',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _exploreProviderOverrides(),
    builder: (context) => _exploreCapture(
      child: ExploreMapScreen(
        enableNetworkTiles: false,
        initialSelectedEventId: memberDiscoveryEvents.first.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_map_distance_ring',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _exploreProviderOverrides(
      deviceLocationBuilder: _CaptureBandraDeviceLocation.new,
    ),
    builder: (context) => _exploreCapture(
      seedFilters: const _ExploreCaptureFilterSeed(
        distance: ExploreDistanceFilter.threeKm,
      ),
      child: const ExploreMapScreen(enableNetworkTiles: false),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_map_loading',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _exploreProviderOverrides(
      feed: const AsyncLoading<ExploreFeedViewModel>(),
    ),
    builder: (context) => _exploreCapture(
      child: const ExploreMapScreen(enableNetworkTiles: false),
    ),
  ),
  ScreenCaptureEntry(
    id: 'explore_map_error',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _exploreProviderOverrides(
      feed: AsyncError<ExploreFeedViewModel>(
        StateError('Capture Explore map feed failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _exploreCapture(
      child: const ExploreMapScreen(enableNetworkTiles: false),
    ),
  ),
  ScreenCaptureEntry(
    id: 'notifications_activity',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(AsyncData(_activityScreenNotifications)),
      watchSignedUpEventCardsProvider(captureViewerUid).overrideWithValue(
        AsyncData(guestEventCardsOf(_dashboardSignedUpEvents)),
      ),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_appeal_sheet',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    includeOverlays: true,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(const AsyncData([])),
      watchSignedUpEventCardsProvider(
        captureViewerUid,
      ).overrideWithValue(const AsyncData([])),
      watchSafetyNoticesProvider.overrideWith(
        (ref, uid) => Stream.value([
          SafetyNotice(
            id: 'restricted',
            kind: SafetyNoticeKind.restriction,
            title: 'You can’t book for 7 days',
            body: 'A host reported two missed events.',
            actionId: 'action-1',
            appealable: true,
            createdAt: _captureNow,
            readAt: null,
          ),
        ]),
      ),
    ],
    builder: (context) => const ActivityScreen(),
    drive: (tester) async {
      await tester.tap(find.text('Appeal'));
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    },
  ),
  ScreenCaptureEntry(
    id: 'notifications_mark_all_read_pending',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(AsyncData(_activityScreenNotifications)),
      watchSignedUpEventCardsProvider(captureViewerUid).overrideWithValue(
        AsyncData(guestEventCardsOf(_dashboardSignedUpEvents)),
      ),
    ],
    builder: (context) => const _ActivityMarkAllReadCapture(
      mode: _ActivityMarkAllReadCaptureMode.pending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'notifications_mark_all_read_error',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(AsyncData(_activityScreenNotifications)),
      watchSignedUpEventCardsProvider(captureViewerUid).overrideWithValue(
        AsyncData(guestEventCardsOf(_dashboardSignedUpEvents)),
      ),
    ],
    builder: (context) => const _ActivityMarkAllReadCapture(
      mode: _ActivityMarkAllReadCaptureMode.error,
    ),
  ),
  ScreenCaptureEntry(
    id: 'notifications_deep_link_error',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(AsyncData(_activityScreenNotifications)),
      watchSignedUpEventCardsProvider(captureViewerUid).overrideWithValue(
        AsyncData(guestEventCardsOf(_dashboardSignedUpEvents)),
      ),
    ],
    builder: (context) => const _ActivityDeepLinkErrorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_uid_loading',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [uidProvider.overrideWithValue(const AsyncLoading())],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_uid_error',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(
        AsyncError<String?>(
          StateError('Capture notification identity failed'),
          StackTrace.empty,
        ),
      ),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_signed_out',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [uidProvider.overrideWithValue(const AsyncData(null))],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_activity_loading',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(const AsyncLoading()),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_activity_error',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(captureViewerUid).overrideWithValue(
        AsyncError<List<ActivityNotification>>(
          StateError('Your notifications didn’t load'),
          StackTrace.empty,
        ),
      ),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_empty',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(const AsyncData(<ActivityNotification>[])),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_text_scale_2',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(AsyncData(_activityScreenNotifications)),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'notifications_reduced_motion',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(AsyncData(_activityScreenNotifications)),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'event_recap_attendees',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_host_photos',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    precache: _eventScenePhotoAssetImages,
    providerOverrides: _eventRecapProviderOverrides(
      hostPhotos: _eventRecapHostPhotos.sublist(1),
    ),
    builder: _eventRecapCapture,
    drive: _driveEventRecapToHostPhotos,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_guest_photos',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    precache: _eventScenePhotoAssetImages,
    providerOverrides: _eventRecapProviderOverrides(
      hostPhotos: _eventRecapHostPhotos,
      guestPhotos: true,
    ),
    builder: _eventRecapCapture,
    drive: _driveEventRecapToHostPhotos,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_host_photos_none',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_host_photo_viewer',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    precache: _eventScenePhotoAssetImages,
    providerOverrides: _eventRecapProviderOverrides(
      hostPhotos: _eventRecapHostPhotos,
      guestPhotos: true,
    ),
    builder: (context) => EventPhotoViewerScreen(
      eventId: _eventRecapEvent.id,
      initialPhotoId: 'capture-guest-photo-0',
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_recap_pick_failed',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    includeOverlays: true,
    providerOverrides: [
      ..._eventRecapProviderOverrides(),
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      swipeRepositoryProvider.overrideWithValue(
        _CaptureFailingSwipeRepository(),
      ),
    ],
    builder: _eventRecapCapture,
    drive: _driveEventRecapPick,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_loading',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      recapValue: const AsyncLoading<EventRecapViewModel?>(),
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_error',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      recapValue: AsyncError<EventRecapViewModel?>(
        StateError('Capture Event Recap failed'),
        StackTrace.empty,
      ),
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_missing_event',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      recapValue: const AsyncData<EventRecapViewModel?>(null),
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_empty_roster',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      recapValue: AsyncData<EventRecapViewModel?>(
        _eventRecapViewModel(attendeeIds: const <String>[], checkedInCount: 1),
      ),
      rosterProfiles: const <String, PublicProfile>{},
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_partial_profiles',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      rosterProfiles: _eventRecapRosterProfiles(
        missingProfileIds: {
          _eventRecapProfiles.last.uid,
          _eventRecapProfiles[_eventRecapProfiles.length - 2].uid,
        },
      ),
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_profile_lookup_loading',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      rosterProfilesValue: const AsyncLoading<Map<String, PublicProfile>>(),
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_profile_lookup_error',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      rosterProfilesValue: AsyncError<Map<String, PublicProfile>>(
        StateError('Capture recap profile lookup failed'),
        StackTrace.empty,
      ),
    ),
    builder: _eventRecapCapture,
  ),
  guestAfterEventCapture,
  ScreenCaptureEntry(
    id: 'event_recap_rated_following',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(
      feedback: EventSuccessFeedback(
        id: 'event-recap-capture_runner-viewer',
        eventId: _eventRecapEvent.id,
        organizerId: _eventRecapEvent.organizerId,
        uid: captureViewerUid,
        welcomeRating: 4,
        structureRating: 4,
        metNewPeopleCount: 3,
        createdAt: DateTime(2026, 5, 30, 9),
        updatedAt: DateTime(2026, 5, 30, 9),
      ),
      followedOrganizerIds: {_dashboardJoinedOrganizer.id},
    ),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_text_scale_2',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    textScale: 2,
    providerOverrides: _eventRecapProviderOverrides(),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_reduced_motion',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _eventRecapProviderOverrides(),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_recap_light_dark',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _eventRecapProviderOverrides(),
    builder: _eventRecapCapture,
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_route_loading',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      eventValue: const AsyncLoading<Event?>(),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_event_load_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      eventValue: AsyncError<Event?>(
        StateError('Capture companion event failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_event_not_found',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      eventValue: const AsyncData<Event?>(null),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_sign_in_required',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      uidValue: const AsyncData<String?>(null),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_no_booking',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      participationValue: const AsyncData<EventParticipation?>(null),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_profile_loading',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      profileValue: const AsyncLoading<UserProfile?>(),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_participation_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      participationValue: AsyncError<EventParticipation?>(
        StateError('Capture companion participation failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_plan_loading',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      planValue: const AsyncLoading<EventSuccessPlan?>(),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_plan_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      planValue: AsyncError<EventSuccessPlan?>(
        StateError('Capture companion plan failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_plan_missing',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      planValue: const AsyncData<EventSuccessPlan?>(null),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_data_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      profileValue: AsyncError<UserProfile?>(
        StateError('Capture companion profile failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_offline',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _eventSuccessCompanionRouteProviderOverrides(
      planValue: AsyncError<EventSuccessPlan?>(
        _eventSuccessCompanionOfflineException(action: 'load event guide'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => EventSuccessCompanionRouteScreen(
      eventId: _eventSuccessCompanionEvent.id,
      initialEvent: _eventSuccessCompanionEvent,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      uidProvider.overrideWith((ref) => Stream.value(captureViewerUid)),
      eventSuccessLiveEffectsControllerProvider.overrideWith(
        (ref) => NoopEventSuccessLiveEffectsController(),
      ),
      eventTicketCodeCapture,
    ],
    builder: (context) => EventSuccessCompanionScreen(
      onSaveCompatibilityAnswers: (_) async {},
      event: _eventSuccessCompanionEvent,
      plan: _eventSuccessCompanionPlan,
      userProfile: captureViewer,
      participation: _eventSuccessCompanionParticipation,
      wingmanRequestCandidates: _matchesListProfiles,
      now: _captureNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_self_check_in',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(minutes: 5),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_self_check_in_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(minutes: 5),
      ),
      mutationMode: EventSuccessCompanionMutationCaptureMode.selfCheckInPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_pre_arrival_planning',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.revealUnlockedPlan,
      participation: EventSuccessCompanionFixtures.signedUpParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_first_hello_start',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.firstHelloPlan,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(minutes: 5),
      ),
      onStartArrivalMission: () async {},
      onSkipArrivalMission: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_first_hello_start_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.firstHelloPlan,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(minutes: 5),
      ),
      onStartArrivalMission: () async {},
      onSkipArrivalMission: () {},
      mutationMode:
          EventSuccessCompanionMutationCaptureMode.firstHelloStartPending,
    ),
  ),
  eventSuccessCompanionFirstHelloAssignedCapture,
  ScreenCaptureEntry(
    id: 'event_success_companion_first_hello_complete_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.firstHelloPlan,
      arrivalMission: EventSuccessCompanionFixtures.arrivalMission,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(minutes: 5),
      ),
      onCompleteArrivalMission: (_, _) async {},
      mutationMode:
          EventSuccessCompanionMutationCaptureMode.firstHelloCompletePending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_compatibility_questionnaire',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.questionnairePlan,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(minutes: 30),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_compatibility_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.questionnairePlan,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(minutes: 30),
      ),
      mutationMode:
          EventSuccessCompanionMutationCaptureMode.compatibilityPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_compatibility_saved',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.questionnairePlan,
      compatibilityResponse:
          EventSuccessCompanionFixtures.compatibilityResponse,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(minutes: 30),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_live_step_context',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.liveStepContextPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      now: EventSuccessCompanionFixtures.racketStart.add(
        const Duration(minutes: 25),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_social_prompt',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.socialPromptPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(minutes: 12),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_conversation_cues',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.conversationCuesPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(minutes: 50),
      ),
    ),
  ),
  eventSuccessCompanionMicroPodAssignmentCapture,
  guestCheckedInQuizCapture,
  ScreenCaptureEntry(
    id: 'event_success_companion_micro_pod_loading_peers',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      assignment: EventSuccessCompanionFixtures.microPodAssignment,
      assignmentPeersLoading: true,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_micro_pod_opted_out',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      microPodsOptedOut: true,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_micro_pod_opt_out_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      assignment: EventSuccessCompanionFixtures.microPodAssignment,
      assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(hours: 1),
      ),
      mutationMode:
          EventSuccessCompanionMutationCaptureMode.microPodsOptOutPending,
    ),
  ),
  // The guest's read-only room map under their pod: six tables, the guest
  // placed at Table 3 and nobody else's position shown.
  ScreenCaptureEntry(
    id: 'event_success_companion_room_map',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    // Scrolls the map's title to the top so the tables fill the frame.
    drive: (tester) async {
      await tester.ensureVisible(find.text('Room map'));
      await tester.pump();
    },
    builder: (context) {
      final pod = EventSuccessCompanionFixtures.microPodAssignment;
      return EventSuccessCompanionScreen(
        onSaveCompatibilityAnswers: (_) async {},
        event: EventSuccessCompanionFixtures.socialEvent,
        plan: EventSuccessCompanionFixtures.basePlan,
        spatialLayout: _companionRoomMapLayout,
        userProfile: EventSuccessCompanionFixtures.viewer,
        participation: EventSuccessCompanionFixtures.attendedParticipation(),
        wingmanRequestCandidates: const [],
        assignment: EventSuccessAssignment(
          id: pod.id,
          eventId: pod.eventId,
          organizerId: pod.organizerId,
          uid: pod.uid,
          moduleId: pod.moduleId,
          label: pod.label,
          displayTitle: pod.displayTitle,
          displaySubtitle: pod.displaySubtitle,
          peerUids: pod.peerUids,
          layoutUnitId: 'round-3',
          source: pod.source,
          createdAt: pod.createdAt,
          updatedAt: pod.updatedAt,
        ),
        assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
        now: EventSuccessCompanionFixtures.socialStart.subtract(
          const Duration(hours: 1),
        ),
      );
    },
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_table_group_rotations',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      assignment: EventSuccessCompanionFixtures.tableAssignment,
      assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_rotation_schedule',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.rotationSchedulePlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_rotation_loading_peers',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.rotationSchedulePlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeersLoading: true,
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_rotation_opted_out',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.rotationSchedulePlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      guidedRotationsOptedOut: true,
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_rotation_opt_out_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.rotationSchedulePlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
      mutationMode:
          EventSuccessCompanionMutationCaptureMode.guidedRotationsOptOutPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_live_reveal_countdown',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.revealCountingDownPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      standings: EventSuccessCompanionFixtures.racketStandings,
      now: EventSuccessCompanionFixtures.racketStart,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_motion_parity',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: _eventSuccessMotionParityEvent,
      plan: _eventSuccessMotionParityPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: _eventSuccessMotionParityEvent,
      ),
      standings: EventSuccessCompanionFixtures.racketStandings,
      now: _eventSuccessMotionParityAnchor.add(const Duration(seconds: 5)),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_live_reveal_unlocked',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.revealUnlockedPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      standings: EventSuccessCompanionFixtures.racketStandings,
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_live_reveal_partner',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.partnersEvent,
      plan: EventSuccessCompanionFixtures.revealUnlockedPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.partnersEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_wingman_request',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.wingmanPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      wingmanRequestCandidates: EventSuccessCompanionFixtures.peers,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_wingman_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.wingmanPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      wingmanRequestCandidates: EventSuccessCompanionFixtures.peers,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(hours: 1),
      ),
      mutationMode:
          EventSuccessCompanionMutationCaptureMode.wingmanRequestPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_wingman_submitted',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.wingmanPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      wingmanRequestCandidates: EventSuccessCompanionFixtures.peers,
      wingmanRequest: EventSuccessCompanionFixtures.wingmanRequest,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_afterglow_feedback',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      existingFeedback: EventSuccessCompanionFixtures.feedback,
      now: EventSuccessCompanionFixtures.socialEvent.endTime.add(
        const Duration(hours: 2),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_feedback_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      existingFeedback: EventSuccessCompanionFixtures.feedback,
      now: EventSuccessCompanionFixtures.socialEvent.endTime.add(
        const Duration(hours: 2),
      ),
      mutationMode: EventSuccessCompanionMutationCaptureMode.feedbackPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_feedback_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      existingFeedback: EventSuccessCompanionFixtures.feedback,
      now: EventSuccessCompanionFixtures.socialEvent.endTime.add(
        const Duration(hours: 2),
      ),
      mutationMode: EventSuccessCompanionMutationCaptureMode.feedbackError,
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_text_scale_2',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    textScale: 2,
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      assignment: EventSuccessCompanionFixtures.microPodAssignment,
      assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_reduced_motion',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    disableAnimations: true,
    builder: (context) => eventSuccessCompanionCapture(
      event: EventSuccessCompanionFixtures.racketEvent,
      plan: EventSuccessCompanionFixtures.revealUnlockedPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(
        event: EventSuccessCompanionFixtures.racketEvent,
      ),
      rotationAssignment: EventSuccessCompanionFixtures.rotationAssignment,
      rotationPeerProfiles: const [EventSuccessCompanionFixtures.peer],
      standings: EventSuccessCompanionFixtures.racketStandings,
      now: EventSuccessCompanionFixtures.racketStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_light_dark',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => eventSuccessCompanionCapture(
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      assignment: EventSuccessCompanionFixtures.microPodAssignment,
      assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
      now: EventSuccessCompanionFixtures.socialStart.subtract(
        const Duration(hours: 1),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_loading',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(
      viewModel: const AsyncLoading<ChatsListViewModel>(),
    ),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_error',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(
      viewModel: AsyncError<ChatsListViewModel>(
        StateError('Capture matches failed'),
        StackTrace.empty,
      ),
      matchesError: StateError('Capture matches failed'),
    ),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_offline',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(
      viewModel: AsyncError<ChatsListViewModel>(
        _matchesOfflineException(action: 'load matches'),
        StackTrace.empty,
      ),
      matchesError: _matchesOfflineException(action: 'load matches'),
    ),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_no_matches_empty',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(
      matches: const <Match>[],
      viewModel: const AsyncData<ChatsListViewModel>(
        ChatsListViewModel(
          newMatches: <ChatThreadPreview>[],
          conversations: <ChatThreadPreview>[],
          totalThreadCount: 0,
        ),
      ),
    ),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_search_open',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(),
    builder: (context) => _matchesListCapture(searchQuery: 'Taylor'),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_search_empty',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(
      viewModel: const AsyncData<ChatsListViewModel>(
        ChatsListViewModel(
          newMatches: <ChatThreadPreview>[],
          conversations: <ChatThreadPreview>[],
          totalThreadCount: 3,
        ),
      ),
    ),
    builder: (context) =>
        _matchesListCapture(searchQuery: 'no dinner runners nearby'),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_duplicate_collapsed',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchesListProviderOverrides(
      matches: _matchesCaptureDuplicateMatches,
    ),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_match_celebration',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ..._matchesListProviderOverrides(),
      watchUserProfileProvider.overrideWith(
        (ref) => Stream.value(ProfileSurfaceFixtures.viewer),
      ),
      celebrationEffectsControllerProvider.overrideWithValue(
        _NoopCelebrationEffectsController(),
      ),
    ],
    builder: (context) => const _MatchCelebrationCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_text_scale_2',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    textScale: 2,
    providerOverrides: _matchesListProviderOverrides(),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_reduced_motion',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: _matchesListProviderOverrides(),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_medium',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.auditMedium,
    providerOverrides: _matchesListProviderOverrides(),
    builder: (context) => _matchesListCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_expanded',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.auditDesktop,
    providerOverrides: _matchesListProviderOverrides(),
    builder: (context) => _matchesListCapture(),
  ),
  matchChatContextCapture,
  ScreenCaptureEntry(
    id: 'match_chat_messages_loading',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(messagesLoading: true),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_messages_error',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      messagesError: StateError('Capture messages failed'),
    ),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_offline',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      messagesError: _matchesOfflineException(
        action: 'load conversation messages',
      ),
    ),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_empty_thread',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      uid: matchChatViewerUid,
      match: _matchChatEmptyMatch,
      messages: const <ChatMessage>[],
      event: _matchChatEmptyEvent,
      publicProfiles: const <PublicProfile>[_matchChatEmptyOtherProfile],
    ),
    builder: (context) => ReferenceChromeSafeArea(
      child: _matchChatCapture(
        match: _matchChatEmptyMatch,
        initialProfile: _matchChatEmptyOtherProfile,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_event_context_fallback',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(includeEvent: false),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_unavailable',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      matchId: 'design-chat-missing',
    ),
    builder: (context) => _matchChatCapture(
      matchId: 'design-chat-missing',
      includeInitialProfile: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_blocked',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      match: MatchesChatSurfaceFixtures.blockedMatch(),
    ),
    builder: (context) =>
        _matchChatCapture(match: MatchesChatSurfaceFixtures.blockedMatch()),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_image_thread',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      messages: MatchesChatSurfaceFixtures.imageMessages,
    ),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_suvbot_controls',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      match: MatchesChatSurfaceFixtures.suvbotMatch(),
      messages: [
        MatchesChatSurfaceFixtures.message(
          id: 'suvbot-msg-1',
          senderId: suvbotUid,
          text: 'I can refresh your seeded demo state.',
          sentAt: MatchesChatSurfaceFixtures.now.subtract(
            const Duration(minutes: 3),
          ),
        ),
      ],
    ),
    builder: (context) =>
        _matchChatCapture(match: MatchesChatSurfaceFixtures.suvbotMatch()),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_suvbot_action_error',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(
      match: MatchesChatSurfaceFixtures.suvbotMatch(),
      messages: const <ChatMessage>[],
      suvbotRepository: MatchesChatFixtureSuvbotRepository(
        error: StateError('Capture Suvbot failed'),
      ),
    ),
    builder: (context) =>
        _matchChatCapture(match: MatchesChatSurfaceFixtures.suvbotMatch()),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_share_card',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.reviewTall,
    builder: (context) => const _ChatShareCardCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_composer_states',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => const _ChatComposerStatesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_keyboard_multiline',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(),
    builder: (context) => _matchChatKeyboardCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_send_failure_snackbar',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(),
    builder: (context) => const _MatchChatFeedbackNoticeCapture(
      message: 'Unable to send message. Please try again.',
    ),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_report_failure_snackbar',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(),
    builder: (context) => const _MatchChatFeedbackNoticeCapture(
      message: 'Unable to submit report. Please try again.',
    ),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_block_confirm_dialog',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _matchChatProviderOverrides(),
    includeOverlays: true,
    builder: (context) =>
        _MatchChatBlockDialogCapture(child: _matchChatCapture()),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_text_scale_2',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    textScale: 2,
    providerOverrides: _matchChatProviderOverrides(),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'match_chat_reduced_motion',
    routeIds: const <String>['chatScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: _matchChatProviderOverrides(),
    builder: (context) => _matchChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'matches_list_context',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: [
      uidProvider.overrideWith((ref) => Stream.value(matchChatViewerUid)),
      eventChatDirectoryProvider.overrideWith(
        (ref) => Stream.value(captureEventGroups),
      ),
      matchRepositoryProvider.overrideWithValue(_matchesListMatchRepository),
      // The list reads everyone's name in one read, not one each.
      publicProfilesByIdsProvider(
        PublicProfilesQuery([
          for (final profile in _matchesListProfiles) profile.uid,
        ]),
      ).overrideWithValue(
        AsyncData({
          for (final profile in _matchesListProfiles) profile.uid: profile,
        }),
      ),
    ],
    builder: (context) => const ChatsListScreen(),
  ),
  // Host Messages and Sends (the redesigned inbox): the people capture
  // fixtures with Messages in each state.
  ScreenCaptureEntry(
    id: 'host_chat_inquiry',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_match_loading',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(matchLoading: true),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_match_error',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      matchError: StateError('Capture host chat failed'),
    ),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_not_found',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      matchId: 'design-host-chat-missing',
    ),
    builder: (context) => _hostChatCapture(matchId: 'design-host-chat-missing'),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_messages_loading',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(messagesLoading: true),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_messages_error',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      messagesError: StateError('Capture host messages failed'),
    ),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_offline',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      messagesError: _matchesOfflineException(
        action: 'load host inquiry messages',
      ),
    ),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_empty_thread',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      messages: const <ChatMessage>[],
    ),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_event_context_fallback',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(includeEvent: false),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_blocked',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      match: _hostInquiryMatch.copyWith(
        status: MatchStatus.blocked,
        blockedBy: MatchesChatSurfaceFixtures.guestUid,
        blockedAt: MatchesChatSurfaceFixtures.now.subtract(
          const Duration(hours: 2),
        ),
      ),
    ),
    builder: (context) => _hostChatCapture(
      match: _hostInquiryMatch.copyWith(
        status: MatchStatus.blocked,
        blockedBy: MatchesChatSurfaceFixtures.guestUid,
        blockedAt: MatchesChatSurfaceFixtures.now.subtract(
          const Duration(hours: 2),
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_text_scale_2',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    textScale: 2,
    providerOverrides: _hostChatProviderOverrides(),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_reduced_motion',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    disableAnimations: true,
    providerOverrides: _hostChatProviderOverrides(),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_light_dark',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _hostChatProviderOverrides(),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_composer_states',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => const _ChatComposerStatesCapture(role: AppRole.host),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_keyboard_multiline',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(),
    builder: (context) => _hostChatKeyboardCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_image_day_separator',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(
      messages: _hostInquiryImageDayMessages,
    ),
    builder: (context) => _hostChatCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_block_confirm_dialog',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.iphone17Pro,
    providerOverrides: _hostChatProviderOverrides(),
    includeOverlays: true,
    builder: (context) =>
        _HostChatBlockDialogCapture(child: _hostChatCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_chat_safety_pending_menu',
    routeIds: const <String>['hostChatScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => const _HostChatSafetyPendingMenuCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_member',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    precache: const <ImageProvider<Object>>[_profilePortraitAssetImage],
    providerOverrides: [
      watchUserProfileProvider.overrideWith(
        (ref) => Stream.value(ProfileSurfaceFixtures.viewer),
      ),
      watchPublicProfileProvider(
        _publicProfileReferenceProfile.uid,
      ).overrideWith((ref) => Stream.value(_publicProfileReferenceProfile)),
    ],
    builder: (context) => _poppableRouteCapture(
      PublicProfileScreen(
        uid: _publicProfileReferenceProfile.uid,
        initialProfile: _publicProfileReferenceProfile,
        sharedRunTitle: 'Sundowner 5K',
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_loading',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(
      profileStream: _captureLoadingStream<PublicProfile?>(),
    ),
    builder: (context) => _publicProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_initial_fallback_loading',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(
      profileStream: _captureLoadingStream<PublicProfile?>(),
    ),
    builder: (context) =>
        _publicProfileCapture(initialProfile: _profileCaptureTargetNoNetwork),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_error',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(
      profileStream: _captureErrorStream<PublicProfile?>(
        'Capture public profile failed',
      ),
    ),
    builder: (context) => _publicProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_offline',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(
      profileStream: Stream<PublicProfile?>.error(
        ProfileSurfaceFixtures.offlineException(action: 'load public profile'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => _publicProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_unavailable',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(
      profileStream: Stream<PublicProfile?>.value(null),
    ),
    builder: (context) => _publicProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_own_profile',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(
      uid: ProfileSurfaceFixtures.ownUid,
      profile: _profileCaptureOwnNoNetwork,
    ),
    builder: (context) =>
        _publicProfileCapture(uid: ProfileSurfaceFixtures.ownUid),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_block_pending',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(),
    builder: (context) => const _PublicProfileReportMutationCapture(
      mode: _PublicProfileReportMutationMode.blockPending,
    ),
    cleanup: _cleanupPublicProfileReportPending,
  ),
  ScreenCaptureEntry(
    id: 'public_profile_report_pending',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(),
    builder: (context) => const _PublicProfileReportMutationCapture(
      mode: _PublicProfileReportMutationMode.pending,
    ),
    cleanup: _cleanupPublicProfileReportPending,
  ),
  ScreenCaptureEntry(
    id: 'public_profile_report_success_snackbar',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _publicProfileProviderOverrides(),
    builder: (context) => const _PublicProfileReportMutationCapture(
      mode: _PublicProfileReportMutationMode.success,
    ),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_report_sheet',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => const _PublicProfileReportSheetCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_report_failed',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewPhone,
    drive: (tester) async {
      await tester.tap(find.byKey(const ValueKey(PersonReportReason.threats)));
      await tester.pump();
      await tester.tap(find.byKey(PersonReportSheet.sendKey));
      await tester.pump();
    },
    builder: (context) => const _PublicProfileReportSheetCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_block_confirmation',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewPhone,
    includeOverlays: true,
    builder: (context) => const _PublicProfileBlockDialogCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_text_scale_2',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _publicProfileProviderOverrides(),
    builder: (context) => _publicProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'public_profile_reduced_motion',
    routeIds: const <String>['publicProfileScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _publicProfileProviderOverrides(),
    builder: (context) => _publicProfileCapture(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_signed_out',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      uid: const AsyncData<String?>(null),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_profile_loading',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      profileStream: _captureLoadingStream<UserProfile?>(),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_profile_error',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      profileStream: _captureErrorStream<UserProfile?>(
        'Capture reviews profile failed',
      ),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_reviews_loading',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      reviews: const AsyncLoading<List<Review>>(),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_reviews_error',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      reviews: AsyncError<List<Review>>(
        StateError('Review history unavailable'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_empty',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      reviews: const AsyncData(<Review>[]),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_list',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_missing_event_context',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _reviewsHistoryProviderOverrides(
      reviews: AsyncData(_reviewHistoryMissingContextReviews),
      events: const AsyncData(<Event>[]),
    ),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_text_scale_2',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _reviewsHistoryProviderOverrides(),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'reviews_history_reduced_motion',
    routeIds: const <String>['reviewsHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _reviewsHistoryProviderOverrides(),
    builder: (context) => const ReviewsHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_application',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(
        captureViewerUid,
      ).overrideWith((ref) => Stream.value(null)),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_second_page',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(
        captureViewerUid,
      ).overrideWith((ref) => Stream.value(null)),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
    drive: _driveLaunchAccessSecondPage,
  ),
  ScreenCaptureEntry(
    id: 'launch_access_loading',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(
        captureViewerUid,
      ).overrideWith((ref) => _captureLoadingStream()),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_submit_pending',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(
        captureViewerUid,
      ).overrideWith((ref) => Stream.value(null)),
    ],
    builder: (context) => const _LaunchAccessSubmitPendingCapture(
      child: LaunchAccessApplicationScreen(),
    ),
    drive: _driveLaunchAccessSecondPage,
  ),
  ScreenCaptureEntry(
    id: 'launch_access_signed_out',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [uidProvider.overrideWithValue(const AsyncData(null))],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_error',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(captureViewerUid).overrideWith(
        (ref) => _captureErrorStream<LaunchAccessApplication?>(
          'Capture launch access application failed',
        ),
      ),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_offline',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(captureViewerUid).overrideWith(
        (ref) => Stream<LaunchAccessApplication?>.error(
          obviousOfflineException(),
          StackTrace.empty,
        ),
      ),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_approved',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(captureViewerUid).overrideWith(
        (ref) => Stream.value(
          const LaunchAccessApplication(
            uid: captureViewerUid,
            status: LaunchAccessApplicationStatus.approvedForProfile,
            city: 'in-mh-mumbai',
          ),
        ),
      ),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_text_scale_2',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(
        captureViewerUid,
      ).overrideWith((ref) => Stream.value(null)),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'launch_access_reduced_motion',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: [
      uidProvider.overrideWithValue(const AsyncData(captureViewerUid)),
      watchLaunchAccessApplicationProvider(
        captureViewerUid,
      ).overrideWith((ref) => Stream.value(null)),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_account',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_profile_loading',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      profileStream: _captureLoadingStream<UserProfile?>(),
    ),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_profile_error',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      profileStream: _captureErrorStream<UserProfile?>(
        'Capture settings profile failed',
      ),
    ),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_profile_offline',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      profileStream: Stream<UserProfile?>.error(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_profile_missing',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      // One that can be read again: the runner rebuilds the screen.
      profileStream: Stream.multi((reads) => reads.add(null)),
    ),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_blocked_loading',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsersStream: _captureLoadingStream<List<BlockedUser>>(),
    ),
    builder: (context) => const BlockedPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_blocked_error',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsersStream: _captureErrorStream<List<BlockedUser>>(
        'Capture blocked users failed',
      ),
    ),
    builder: (context) => const BlockedPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_blocked_offline',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsersStream: Stream<List<BlockedUser>>.error(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const BlockedPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_blocked_empty',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const BlockedPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_blocked_list',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsers: _settingsBlockedUsers,
      publicProfiles: UtilitySurfaceFixtures.blockedPublicProfiles,
    ),
    builder: (context) => const BlockedPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_text_scale_2',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsers: _settingsBlockedUsers,
      publicProfiles: UtilitySurfaceFixtures.blockedPublicProfiles,
    ),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_reduced_motion',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    disableAnimations: true,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsers: _settingsBlockedUsers,
      publicProfiles: UtilitySurfaceFixtures.blockedPublicProfiles,
    ),
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_external_link_pending',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ..._settingsAccountProviderOverrides(),
      externalUrlLauncherProvider.overrideWithValue(
        _capturePendingExternalLauncher,
      ),
    ],
    drive: _driveSettingsHelp,
    cleanup: _resetSettingsHelpLink,
    builder: (context) => const _SettingsWithHelpLinkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'settings_external_link_failure',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    includeOverlays: true,
    providerOverrides: [
      ..._settingsAccountProviderOverrides(),
      externalUrlLauncherProvider.overrideWithValue(
        _captureFailedExternalLauncher,
      ),
    ],
    drive: _driveSettingsHelp,
    cleanup: _resetSettingsHelpLink,
    builder: (context) => const _SettingsWithHelpLinkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'settings_preference_pending',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.preferencePending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_preference_error',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ..._settingsAccountProviderOverrides(),
      userProfileRepositoryProvider.overrideWithValue(
        _CaptureEditableProfileRepository(
          profile: captureViewer,
          updateError: StateError('Capture preference save failed'),
        ),
      ),
    ],
    drive: _driveSettingsPreference,
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_preference_offline',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: [
      ..._settingsAccountProviderOverrides(),
      userProfileRepositoryProvider.overrideWithValue(
        _CaptureEditableProfileRepository(
          profile: captureViewer,
          updateError: obviousOfflineException(),
        ),
      ),
    ],
    drive: _driveSettingsPreference,
    builder: (context) => const SettingsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'settings_delete_pending',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.deletePending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_delete_error',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.deleteError,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_delete_offline',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.deleteOffline,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_sign_out_pending',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.signOutPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_sign_out_error',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.signOutError,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_sign_out_offline',
    routeIds: const <String>['settingsScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.signOutOffline,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_unblock_pending',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsers: _settingsBlockedUsers,
      publicProfiles: UtilitySurfaceFixtures.blockedPublicProfiles,
    ),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.unblockPending,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_unblock_error',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsers: _settingsBlockedUsers,
      publicProfiles: UtilitySurfaceFixtures.blockedPublicProfiles,
    ),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.unblockError,
    ),
  ),
  ScreenCaptureEntry(
    id: 'settings_unblock_offline',
    routeIds: const <String>['blockedPeopleScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _settingsAccountProviderOverrides(
      blockedUsers: _settingsBlockedUsers,
      publicProfiles: UtilitySurfaceFixtures.blockedPublicProfiles,
    ),
    builder: (context) => const _SettingsMutationCapture(
      mode: _SettingsMutationCaptureMode.unblockOffline,
    ),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_uid_loading',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      uid: const AsyncLoading<String?>(),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_signed_out',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      uid: const AsyncData<String?>(null),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_uid_error',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      uid: AsyncError<String?>(
        StateError('Payment identity unavailable'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_uid_offline',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      uid: AsyncError<String?>(obviousOfflineException(), StackTrace.empty),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_loading',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      payments: const AsyncLoading<List<Payment>>(),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_error',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      payments: AsyncError<List<Payment>>(
        StateError('Payment history unavailable'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_payments_offline',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      payments: AsyncError<List<Payment>>(
        obviousOfflineException(),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_empty',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      payments: const AsyncData(<Payment>[]),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_populated',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_receipt_sheet',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) =>
        _PaymentReceiptSheetCapture(payment: _paymentHistoryPayments.first),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_failed_signup_receipt_sheet',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => _PaymentReceiptSheetCapture(
      payment: _paymentHistoryPayments.firstWhere(
        (payment) => payment.signUpFailed,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_support_snackbar',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    builder: (context) => _PaymentSupportNoticeCapture(
      payment: _paymentHistoryPayments.firstWhere(
        (payment) => payment.signUpFailed,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_missing_event_title',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      events: AsyncData(_paymentHistoryEvents.take(3).toList()),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_event_title_loading',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      events: const AsyncLoading<List<Event>>(),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_event_title_error',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _paymentHistoryProviderOverrides(
      events: AsyncError<List<Event>>(
        StateError('Capture payment event-title lookup failed'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_text_scale_2',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewTall,
    textScale: 2,
    providerOverrides: _paymentHistoryProviderOverrides(),
    builder: (context) => const PaymentHistoryScreen(),
  ),
  ScreenCaptureEntry(
    id: 'payment_history_reduced_motion',
    routeIds: const <String>['paymentHistoryScreen'],
    device: CaptureDevice.reviewPhone,
    disableAnimations: true,
    providerOverrides: _paymentHistoryProviderOverrides(),
    builder: (context) => const PaymentHistoryScreen(),
  ),
];

ScreenCaptureEntry findScreenCapture(String id) {
  final marketing = marketingScreenCaptures[id];
  if (marketing != null) return withQuietReads(marketing());
  for (final entry in screenCaptureCatalog) {
    if (entry.id == id) return withQuietReads(entry);
  }
  throw ArgumentError.value(id, 'id', 'Unknown screen capture id.');
}

class _ExploreCaptureStateSeed extends ConsumerStatefulWidget {
  const _ExploreCaptureStateSeed({
    required this.child,
    this.searchQuery,
    this.seedFilters = const _ExploreCaptureFilterSeed(),
    this.city,
  });

  final Widget child;
  final String? searchQuery;
  final _ExploreCaptureFilterSeed seedFilters;
  final CityData? city;

  @override
  ConsumerState<_ExploreCaptureStateSeed> createState() =>
      _ExploreCaptureStateSeedState();
}

class _ExploreCaptureStateSeedState
    extends ConsumerState<_ExploreCaptureStateSeed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(selectedExploreCityProvider.notifier)
          .setCity(widget.city ?? memberDiscoveryCities.first);
      final query = widget.searchQuery;
      if (query != null) {
        ref.read(exploreSearchQueryProvider.notifier).setQuery(query);
      }
      widget.seedFilters.apply(ref.read(exploreFiltersProvider.notifier));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ExploreCaptureFilterSeed {
  const _ExploreCaptureFilterSeed({
    this.time,
    this.format,
    this.distance,
    this.activity,
    this.highRatedOnly = false,
  });

  final ExploreTimeFilter? time;
  final CatchFormat? format;
  final ExploreDistanceFilter? distance;
  final ActivityKind? activity;
  final bool highRatedOnly;

  void apply(ExploreFilters notifier) {
    final timeValue = time;
    if (timeValue != null) notifier.setTimeFilter(timeValue);
    final formatValue = format;
    if (formatValue != null) notifier.setFormat(formatValue);
    final distanceValue = distance;
    if (distanceValue != null) notifier.setDistanceFilter(distanceValue);
    final activityValue = activity;
    if (activityValue != null) notifier.toggleActivityTag(activityValue.name);
    if (highRatedOnly) notifier.toggleHighRatedOnly();
  }
}

/// The guest event cards the history lists read, from capture events.
AsyncValue<Map<String, GuestEventCard>> _captureCardsById(
  AsyncValue<List<Event>> events,
) => switch (events) {
  AsyncData(:final value) => AsyncData({
    for (final event in value) event.id: guestEventCardOf(event),
  }),
  AsyncError(:final error, :final stackTrace) => AsyncError(error, stackTrace),
  _ => const AsyncLoading(),
};

/// The guest event cards capture events would carry.
AsyncValue<List<GuestEventCard>> _captureCardsAsync(
  AsyncValue<List<Event>> events,
) => switch (events) {
  AsyncData(:final value) => AsyncData(guestEventCardsOf(value)),
  AsyncError(:final error, :final stackTrace) => AsyncError(error, stackTrace),
  _ => const AsyncLoading(),
};
