// Empty, loading and failed states of the guest app: each entry draws the route's own
// screen with one read still waiting, refused, or answered with nothing.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/launch_access_repository.dart';
import 'package:catch_account/domain/launch_access_application.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_connections/domain/match.dart';
import 'package:catch_consumer_app/calendar/calendar_screen.dart';
import 'package:catch_consumer_app/calendar/saved_events_screen.dart';
import 'package:catch_consumer_app/catches/event_recap_screen.dart';
import 'package:catch_consumer_app/catches/event_recap_view_model.dart';
import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_consumer_app/explore/explore_cross_paths_provider.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_consumer_app/explore/explore_screen.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/home/activity_screen.dart';
import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/near_you_events.dart';
import 'package:catch_consumer_app/launch_access/launch_access_application_screen.dart';
import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_events/data/event_host_photos_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_messaging/data/activity_notification_repository.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/frame/force_update/update_required_screen.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_profiles/data/public_profiles_lookup.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_safety/data/safety_notice_repository.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_viewer.dart';
import 'package:catch_test_support/ui_captures/shared/member_discovery_fixtures.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/event_success_companion_capture.dart';
import '../shared/member_discovery_items.dart';

final _now = DateTime(2026, 6, 11, 10);

final guestStateCaptures = <ScreenCaptureEntry>[
  // Your plans and Saved.
  ScreenCaptureEntry(
    id: 'guest_plans_empty_alone',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(),
    builder: (context) => CalendarScreen(referenceNow: _now),
  ),
  ScreenCaptureEntry(
    id: 'guest_saved_empty_alone',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(),
    builder: (context) => SavedEventsScreen(referenceNow: _now),
  ),
  ScreenCaptureEntry(
    id: 'guest_saved_empty_nearby',
    routeIds: const <String>['savedEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(nearby: true),
    builder: (context) => SavedEventsScreen(referenceNow: _now),
  ),
  ScreenCaptureEntry(
    id: 'guest_activity_empty',
    routeIds: const <String>['notificationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: <Object>[
      ..._account(() => Stream.value(captureViewer)),
      watchActivityNotificationsProvider(
        captureViewerUid,
      ).overrideWithValue(const AsyncData(<ActivityNotification>[])),
      watchSafetyNoticesProvider(
        captureViewerUid,
      ).overrideWithValue(const AsyncData(<SafetyNotice>[])),
    ],
    builder: (context) => const ActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_plans_empty_nearby',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(nearby: true),
    builder: (context) => CalendarScreen(referenceNow: _now),
  ),
  ScreenCaptureEntry(
    id: 'guest_plans_nothing_booked',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(saved: [memberDiscoveryEvents[1]]),
    builder: (context) => CalendarScreen(referenceNow: _now),
  ),
  ScreenCaptureEntry(
    id: 'guest_plans_nothing_saved',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(booked: [memberDiscoveryEvents[0]]),
    builder: (context) => CalendarScreen(referenceNow: _now),
  ),
  ScreenCaptureEntry(
    id: 'guest_plans_empty_day',
    routeIds: const <String>['calendarScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plans(
      booked: [memberDiscoveryEvents[0]],
      saved: [memberDiscoveryEvents[1]],
    ),
    builder: (context) => CalendarScreen(
      referenceNow: _now,
      initialSelectedDate: DateTime(2026, 6, 14),
    ),
  ),
  // Explore and its map.
  ScreenCaptureEntry(
    id: 'guest_explore_search_loading',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _explore(
      feed: const ExploreFeedViewModel(items: [], searchPending: true),
      query: 'quiz',
    ),
    builder: (context) => const ExploreScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_explore_search_error',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _explore(
      feed: ExploreFeedViewModel(
        items: const [],
        searchError: StateError('Search unavailable'),
      ),
      query: 'quiz',
    ),
    builder: (context) => const ExploreScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_explore_search_nearby',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _explore(
      feed: const ExploreFeedViewModel(items: []),
      query: 'pottery wheel',
      nearby: true,
    ),
    builder: (context) => const ExploreScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_explore_tonight_one_format',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _explore(
      feed: ExploreFeedViewModel(items: [memberDiscoveryItems[1]]),
      filters: const ExploreFilterSelection(format: CatchFormat.dinner),
    ),
    builder: (context) => const ExploreScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_explore_week_row_empty',
    routeIds: const <String>['exploreScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _explore(feed: const ExploreFeedViewModel(items: [])),
    builder: (context) => const ExploreScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_explore_map_out_of_range',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _explore(
      feed: const ExploreFeedViewModel(items: []),
      filters: const ExploreFilterSelection(
        distanceFilter: ExploreDistanceFilter.threeKm,
      ),
    ),
    builder: (context) => const ExploreMapScreen(enableNetworkTiles: false),
  ),
  ScreenCaptureEntry(
    id: 'guest_explore_map_no_match',
    routeIds: const <String>['exploreMapScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _explore(
      feed: const ExploreFeedViewModel(items: []),
      filters: const ExploreFilterSelection(highRatedOnly: true),
    ),
    builder: (context) => const ExploreMapScreen(enableNetworkTiles: false),
  ),
  // Chats: the groups a guest is in.
  ScreenCaptureEntry(
    id: 'guest_chat_groups_empty',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groups(() => Stream.value(const <EventChatAccess>[])),
    builder: (context) => const ChatsListScreen(view: ChatsView.groups),
  ),
  ScreenCaptureEntry(
    id: 'guest_chat_groups_loading',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groups(_never),
    builder: (context) => const ChatsListScreen(view: ChatsView.groups),
  ),
  ScreenCaptureEntry(
    id: 'guest_chat_groups_error',
    routeIds: const <String>['matchesListScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groups(_refused),
    builder: (context) => const ChatsListScreen(view: ChatsView.groups),
  ),
  // After the event, and at it.
  ScreenCaptureEntry(
    id: 'guest_recap_no_photo',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _recap(
      () => Stream.value(buildUser(uid: captureViewerUid)),
    ),
    builder: (context) => EventRecapScreen(eventId: _recapEvent.id),
  ),
  ScreenCaptureEntry(
    id: 'guest_recap_people_loading',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _recap(_never),
    builder: (context) => EventRecapScreen(eventId: _recapEvent.id),
  ),
  ScreenCaptureEntry(
    id: 'guest_recap_people_error',
    routeIds: const <String>['eventRecapScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _recap(_refused),
    builder: (context) => EventRecapScreen(eventId: _recapEvent.id),
  ),
  ScreenCaptureEntry(
    id: 'guest_companion_intro_nobody',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => _companion(),
  ),
  ScreenCaptureEntry(
    id: 'guest_companion_intro_loading',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => _companion(loading: true),
  ),
  ScreenCaptureEntry(
    id: 'guest_companion_intro_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: eventSuccessCompanionProviderOverrides(),
    builder: (context) => _companion(onRetry: () {}),
  ),
  // Memberships.
  ScreenCaptureEntry(
    id: 'guest_memberships_empty',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(
      () => Stream.value(const <HostMembership>[]),
    ),
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_memberships_loading',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_never),
    builder: (context) => const MyMembershipsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_memberships_error',
    routeIds: const <String>['myMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(_refused),
    builder: (context) => const MyMembershipsScreen(),
  ),
  // Edit profile.
  ScreenCaptureEntry(
    id: 'guest_profile_edit_no_profile',
    routeIds: const <String>['profileEditScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _account(() => Stream.value(null)),
    builder: (context) => const ProfileEditScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_profile_edit_loading',
    routeIds: const <String>['profileEditScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _account(_never),
    builder: (context) => const ProfileEditScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_profile_edit_error',
    routeIds: const <String>['profileEditScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _account(_refused),
    builder: (context) => const ProfileEditScreen(),
  ),
  // Early access, and a version too old to run.
  ScreenCaptureEntry(
    id: 'guest_launch_access_sent',
    routeIds: const <String>['launchAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: <Object>[
      ..._account(() => Stream.value(captureViewer)),
      watchLaunchAccessApplicationProvider(captureViewerUid).overrideWith(
        (ref) => Stream.value(
          const LaunchAccessApplication(
            uid: captureViewerUid,
            status: LaunchAccessApplicationStatus.paused,
            city: 'in-mh-mumbai',
          ),
        ),
      ),
    ],
    builder: (context) => const LaunchAccessApplicationScreen(),
  ),
  ScreenCaptureEntry(
    id: 'guest_update_required',
    routeIds: const <String>['loadingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (context) => UpdateRequiredBody(onUpdateNow: () {}),
  ),
];

/// A read that never answers.
Stream<T> _never<T>() => StreamController<T>().stream;

/// A read the backend refused.
Stream<T> _refused<T>() => Stream<T>.error(StateError('Read refused'));

List<Object> _account(Stream<UserProfile?> Function() profile) => <Object>[
  uidProvider.overrideWithValue(const AsyncData<String?>(captureViewerUid)),
  watchUserProfileProvider.overrideWith((ref) => profile()),
];

/// This week's real events near the guest, or none.
List<Object> _nearby(bool any) => <Object>[
  dashboardNowProvider.overrideWithValue(_now),
  organizersRepositoryProvider.overrideWithValue(const _Organizers()),
  nearYouEventsProvider.overrideWith(
    (ref, _) => (
      city: null,
      events: DashboardSectionModel<List<Event>>.data(
        any ? memberDiscoveryEvents.take(3).toList() : const <Event>[],
      ),
    ),
  ),
];

List<Object> _plans({
  List<Event> booked = const [],
  List<Event> saved = const [],
  bool nearby = false,
}) => <Object>[
  ..._account(() => Stream.value(captureViewer)),
  ..._nearby(nearby),
  watchSignedUpEventCardsProvider(
    captureViewerUid,
  ).overrideWithValue(AsyncData(guestEventCardsOf(booked))),
  watchSavedEventCardsProvider(
    captureViewerUid,
  ).overrideWithValue(AsyncData(guestEventCardsOf(saved))),
  watchAttendedEventCardsProvider(
    captureViewerUid,
  ).overrideWithValue(AsyncData(guestEventCardsOf(const []))),
];

List<Object> _explore({
  required ExploreFeedViewModel feed,
  String query = '',
  ExploreFilterSelection filters = const ExploreFilterSelection(),
  bool nearby = false,
}) => <Object>[
  ..._account(() => Stream.value(captureViewer)),
  ..._nearby(nearby),
  cityListProvider.overrideWith((ref) async => memberDiscoveryCities),
  selectedExploreCityProvider.overrideWith(_City.new),
  deviceLocationProvider.overrideWith(CaptureDeviceLocation.new),
  exploreDiscoveryReferenceNowProvider.overrideWithValue(_now),
  exploreSearchQueryProvider.overrideWith(() => _Query(query)),
  exploreFiltersProvider.overrideWith(() => _Filters(filters)),
  exploreSourceOrganizersProvider.overrideWithValue(
    AsyncData(memberDiscoveryOrganizers),
  ),
  exploreOrganizersViewModelProvider.overrideWithValue(
    AsyncData(
      ExploreViewModel.partition(
        organizers: query.isEmpty ? memberDiscoveryOrganizers : const [],
        joinedOrganizerIds: const <String>{},
      ),
    ),
  ),
  exploreFeedViewModelProvider.overrideWithValue(AsyncData(feed)),
  exploreCrossPathsSuggestionsProvider.overrideWithValue(const AsyncData([])),
  exploreRecommendationsProvider.overrideWithValue(const AsyncData([])),
];

List<Object> _groups(Stream<List<EventChatAccess>> Function() groups) =>
    <Object>[
      ..._account(() => Stream.value(captureViewer)),
      watchMatchesForUserProvider(
        captureViewerUid,
      ).overrideWith((ref) => Stream.value(const <Match>[])),
      eventChatDirectoryProvider.overrideWith((ref) => groups()),
    ];

List<Object> _memberships(Stream<List<HostMembership>> Function() read) =>
    <Object>[
      ..._account(() => Stream.value(captureViewer)),
      watchMyHostMembershipsProvider(
        captureViewerUid,
      ).overrideWith((ref) => read()),
    ];

Widget _companion({bool loading = false, VoidCallback? onRetry}) =>
    eventSuccessCompanionCapture(
      plan: EventSuccessCompanionFixtures.wingmanPlan,
      participation: EventSuccessCompanionFixtures.attendedParticipation(),
      wingmanCandidatesLoading: loading,
      onRetryWingmanCandidates: onRetry,
      now: EventSuccessCompanionFixtures.socialStart.add(
        const Duration(hours: 1),
      ),
    );

final _recapEvent = memberDiscoveryEvents.first.copyWith(
  id: 'guest-states-recap',
  startTime: DateTime.now().subtract(const Duration(hours: 5)),
  endTime: DateTime.now().subtract(const Duration(hours: 3)),
);

/// The recap of a room of two, with [profile] as the guest's own read.
List<Object> _recap(Stream<UserProfile?> Function() profile) {
  final event = _recapEvent;
  const people = ['rhea', 'dev'];
  return <Object>[
    ..._account(profile),
    eventRecapViewModelProvider(event.id).overrideWith(
      (ref) => AsyncData<EventRecapViewModel?>(
        EventRecapViewModel(
          event: event,
          attendeeIds: people,
          checkedInCount: 3,
        ),
      ),
    ),
    publicProfilesByIdsProvider(PublicProfilesQuery(people)).overrideWithValue(
      AsyncData({
        'rhea': buildPublicProfile(uid: 'rhea', name: 'Rhea'),
        'dev': buildPublicProfile(uid: 'dev', name: 'Dev'),
      }),
    ),
    watchOrganizerProvider(event.organizerId).overrideWith(
      (ref) => Stream<Organizer?>.value(memberDiscoveryOrganizers.first),
    ),
    watchEventParticipationProvider(event.id, captureViewerUid).overrideWith(
      (ref) => Stream<EventParticipation?>.value(
        buildEventParticipation(
          event: event,
          uid: captureViewerUid,
          status: EventParticipationStatus.attended,
        ),
      ),
    ),
    watchUserEventSuccessFeedbackProvider(
      eventId: event.id,
      uid: captureViewerUid,
    ).overrideWith((ref) => Stream<EventSuccessFeedback?>.value(null)),
    watchUserEventSuccessAssignmentProvider(
      eventId: event.id,
      uid: captureViewerUid,
    ).overrideWith((ref) => Stream<EventSuccessAssignment?>.value(null)),
    eventChatAccessProvider(event.id).overrideWith(
      (ref) async => EventChatAccess(
        eventId: event.id,
        title: event.title,
        organizerId: event.organizerId,
        roomStatus: 'open',
        roomRevision: 1,
        membershipStatus: 'joined',
        membershipRevision: 1,
        canManage: false,
        canJoin: true,
        canReadMessages: true,
        profileClaimRequired: false,
        termsVersion: 'event-chat-v1',
      ),
    ),
    watchActiveEventsForOrganizerProvider.overrideWith(
      (ref, _) => Stream.value(const <Event>[]),
    ),
    currentUserFollowedOrganizerIdsProvider.overrideWithValue(
      const AsyncData(<String>{}),
    ),
    eventHostPhotoAlbumProvider(event.id).overrideWith(
      (ref) async => EventHostPhotoAlbum(
        eventId: event.id,
        organizerName: null,
        access: EventHostPhotoAccess.none,
        maxPhotos: 20,
        photos: const [],
        urlsExpireAt: DateTime(2100),
      ),
    ),
  ];
}

class _City extends SelectedExploreCity {
  @override
  CityData build() => memberDiscoveryCities.first;

  // Picking the city from the location would clear the search and filters.
  @override
  void autoSelectCity(CityData city) {}
}

class _Query extends ExploreSearchQuery {
  _Query(this.query);

  final String query;

  @override
  String build() => query;
}

class _Filters extends ExploreFilters {
  _Filters(this.filters);

  final ExploreFilterSelection filters;

  @override
  ExploreFilterSelection build() => filters;
}

/// Only the names under the event cards.
class _Organizers implements OrganizersRepository {
  const _Organizers();

  @override
  Future<Organizer?> fetchOrganizer(String organizerId) async =>
      memberDiscoveryOrganizers
          .where((organizer) => organizer.id == organizerId)
          .firstOrNull;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
