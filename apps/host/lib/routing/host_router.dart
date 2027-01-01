// size-exemption: the Host app's canonical route graph; check_route_inventory.mjs allows GoRoute only here and in consumer_router.dart.
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/create/edit_event_route_screen.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/events/access/event_door_screen.dart';
import 'package:catch_host_app/events/access/event_guest_sources_screen.dart';
import 'package:catch_host_app/events/access/event_share_screen.dart';
import 'package:catch_host_app/events/event_close_out_screen.dart';
import 'package:catch_host_app/events/event_defaults_screen.dart';
import 'package:catch_host_app/events/event_plan_screen.dart';
import 'package:catch_host_app/events/event_publish_screen.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/events/rehearsal_screen.dart';
import 'package:catch_host_app/forms/form_automations_screen.dart';
import 'package:catch_host_app/forms/form_new_screen.dart';
import 'package:catch_host_app/forms/form_payments_screen.dart';
import 'package:catch_host_app/forms/form_preview_screen.dart';
import 'package:catch_host_app/forms/form_questions_screen.dart';
import 'package:catch_host_app/forms/form_screen.dart';
import 'package:catch_host_app/forms/form_settings_screen.dart';
import 'package:catch_host_app/forms/form_share_screen.dart';
import 'package:catch_host_app/forms/host_form_response_query_controller.dart';
import 'package:catch_host_app/forms/host_form_workspace_state.dart';
import 'package:catch_host_app/forms/offer_screen.dart';
import 'package:catch_host_app/forms/offer_settings_screen.dart';
import 'package:catch_host_app/forms/response_screen.dart';
import 'package:catch_host_app/forms/responses_screen.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/insights/host_event_reviews_screen.dart';
import 'package:catch_host_app/insights/host_insights_screen.dart';
import 'package:catch_host_app/insights/host_reviews_screen.dart';
import 'package:catch_host_app/live/rehearsal/host_event_rehearsal_start_screen.dart';
import 'package:catch_host_app/onboarding/host_create_organizer_screen.dart';
import 'package:catch_host_app/onboarding/host_start_screen.dart';
import 'package:catch_host_app/onboarding/sign_in_screen.dart';
import 'package:catch_host_app/organizer/agent_activity_screen.dart';
import 'package:catch_host_app/organizer/agents_screen.dart';
import 'package:catch_host_app/organizer/bill_screen.dart';
import 'package:catch_host_app/organizer/help_screen.dart';
import 'package:catch_host_app/organizer/journey_screen.dart';
import 'package:catch_host_app/organizer/live_guide_screen.dart';
import 'package:catch_host_app/organizer/memberships_screen.dart';
import 'package:catch_host_app/organizer/messaging_screen.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_host_app/organizer/page_notes_screen.dart';
import 'package:catch_host_app/organizer/payments_screen.dart';
import 'package:catch_host_app/organizer/sales_screen.dart';
import 'package:catch_host_app/organizer/settings_screen.dart';
import 'package:catch_host_app/organizer/team/access_screen.dart';
import 'package:catch_host_app/organizer/team/host_agents_screen.dart';
import 'package:catch_host_app/organizer/team/invite_screen.dart';
import 'package:catch_host_app/organizer/team_screen.dart';
import 'package:catch_host_app/organizer/web_address_screen.dart';
import 'package:catch_host_app/people/add_person_screen.dart';
import 'package:catch_host_app/people/automations_screen.dart';
import 'package:catch_host_app/people/compose_screen.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/host_audience_view.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_host_app/people/saved_group_screen.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_attendance_screen.dart';
import 'package:catch_host_app/programs/planner/program_create_screen.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_rooms_screen.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_share_screen.dart';
import 'package:catch_host_app/programs/planner/program_trips_screen.dart';
import 'package:catch_host_app/programs/planner/programs_home_screen.dart';
import 'package:catch_host_app/programs/program_hotel_rooms_screen.dart';
import 'package:catch_host_app/programs/staff/staff_alerts_screen.dart';
import 'package:catch_host_app/programs/staff/staff_arrivals_screen.dart';
import 'package:catch_host_app/programs/staff/staff_assignments_screen.dart';
import 'package:catch_host_app/programs/staff/staff_departures_screen.dart';
import 'package:catch_host_app/programs/staff/staff_dispatch_screen.dart';
import 'package:catch_host_app/programs/staff/staff_door_screen.dart';
import 'package:catch_host_app/programs/staff/staff_event_screen.dart';
import 'package:catch_host_app/programs/staff/staff_guests_screen.dart';
import 'package:catch_host_app/programs/staff/staff_jobs_screen.dart';
import 'package:catch_host_app/programs/staff/staff_lead_screen.dart';
import 'package:catch_host_app/routing/host_legacy_redirects.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_host_app/routing/shell/host_shell_screen.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/chat/chat_screen.dart';
import 'package:catch_pages/chat/event_chat_participants_screen.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_pages/chat/event_profile_screen.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event_map/event_location_map_screen.dart';
import 'package:catch_pages/frame/routing/route_not_found_screen.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_pages/organizer/organizer_detail_screen.dart';
import 'package:catch_pages/profile/public_profile_screen.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_inbox_route.dart';
part 'host_response_review_routes.dart';
part 'host_route_extras.dart';
part 'host_organizer_route_screen.dart';
part 'host_router.g.dart';
part 'host_workspace_destination.dart';
part 'host_workspace_index_screen.dart';

@visibleForTesting
/// The organiser whose planner home `/host/programs?view=home` opens, or
/// null for a legacy Programs link (which redirects to Events).
String? hostProgramsHomeOrganizer(Uri uri) {
  final organizerId = uri.queryParameters['organizerId'];
  return uri.queryParameters['view'] == 'home' &&
          organizerId != null &&
          organizerId.isNotEmpty
      ? organizerId
      : null;
}

String hostProgramsLegacyRedirect(Uri uri) =>
    uri.replace(path: Routes.hostEventsScreen.path).toString();

/// The Organiser tab's deep links. `editField` opens the editor that owns
/// the field: the event policy for the main activity, admission, ages and
/// cancellation, the page editor for the rest. Otherwise `tab` picks the
/// page editor, its Notes, Settings, Connected agents (with `agentId`, what that one
/// did), Insights or the public page;
/// anything else opens the tab itself.
@visibleForTesting
Widget hostOrganizerScreenForUri(Uri uri) {
  final organizerId = uri.queryParameters['organizerId'];
  final editField = uri.queryParameters['editField'];
  if (editField != null) {
    return _hostOrganizerPolicyFields.contains(editField)
        ? HostOrganizerRouteScreen(
            organizerId: organizerId,
            builder: (context, organizerId) =>
                HostEventDefaultsScreen(organizerId: organizerId),
          )
        : OrganizerPageEditScreen(initialOrganizerId: organizerId);
  }
  return switch (uri.queryParameters['tab']) {
    'page' ||
    'edit' => OrganizerPageEditScreen(initialOrganizerId: organizerId),
    'notes' => OrganizerPageNotesScreen(initialOrganizerId: organizerId),
    'settings' => OrganizerSettingsScreen(initialOrganizerId: organizerId),
    'agents' => switch (uri.queryParameters['agentId']) {
      final agentId? when agentId.isNotEmpty => OrganizerAgentActivityScreen(
        connectionId: agentId,
        initialOrganizerId: organizerId,
      ),
      _ => OrganizerAgentsScreen(initialOrganizerId: organizerId),
    },
    'help' => const OrganizerHelpScreen(),
    'journey' => OrganizerJourneyScreen(initialOrganizerId: organizerId),
    'webAddress' => OrganizerWebAddressScreen(initialOrganizerId: organizerId),
    'insights' => HostInsightsScreen(initialOrganizerId: organizerId),
    'preview' when organizerId != null && organizerId.isNotEmpty =>
      OrganizerDetailScreen(organizerId: organizerId),
    _ => OrganizerScreen(initialOrganizerId: organizerId),
  };
}

const _hostOrganizerPolicyFields = {
  'primaryActivityKind',
  'admissionPreset',
  'ageRange',
  'cancellationPolicyId',
};

/// Legacy query links resolve to the same typed record route as user
/// navigation. The old Requests tab (`view=requests`) opens Today's requests
/// queue.
@visibleForTesting
String? hostAudienceRecordRedirect(Uri uri) {
  if (uri.queryParameters['view'] == HostAudienceView.requests.name) {
    return uri.replace(path: Routes.hostTodayScreen.path).toString();
  }
  final response = uri.queryParameters['responseId'];
  final application = uri.queryParameters['applicationId'];
  if (response == null && application == null) return null;
  final route = response != null
      ? Routes.hostFormResponseDetailScreen
      : Routes.hostApplicationDetailScreen;
  return uri
      .replace(
        path: route.path.replaceFirst(
          response != null ? ':responseId' : ':applicationId',
          Uri.encodeComponent(response ?? application!),
        ),
        queryParameters:
            {
                ...uri.queryParameters,
                if (uri.queryParameters['contactId'] != null)
                  '_parentContactId': uri.queryParameters['contactId']!,
              }
              ..remove('responseId')
              ..remove('applicationId')
              ..remove('contactId'),
      )
      .toString();
}

/// One form's route: its page, questions, answers or settings on the
/// system; its payments on the form workspace.
@visibleForTesting
Widget hostFormScreenForUri(
  Uri uri, {
  required String organizerId,
  required String formId,
}) {
  return switch (hostFormViewFromQuery(uri.queryParameters['view'])) {
    HostFormWorkspaceView.questions => HostFormQuestionsScreen(
      organizerId: organizerId,
      formId: formId,
    ),
    HostFormWorkspaceView.responses => HostResponsesScreen(
      organizerId: organizerId,
      formId: formId,
    ),
    HostFormWorkspaceView.settings => HostFormSettingsScreen(
      organizerId: organizerId,
      formId: formId,
    ),
    HostFormWorkspaceView.payments => HostFormPaymentsScreen(
      organizerId: organizerId,
      formId: formId,
    ),
    _ => HostFormScreen(organizerId: organizerId, formId: formId),
  };
}

/// A form's responses on the People tab's audience route. Every other
/// view draws the People screen through [hostPeopleScreenForUri].
@visibleForTesting
Widget hostAudienceScreenForUri(Uri uri) {
  final organizerId = uri.queryParameters['organizerId'];
  return switch (hostAudienceViewFromName(uri.queryParameters['view'])) {
    HostAudienceView.responses when organizerId != null => HostResponsesScreen(
      organizerId: organizerId,
      formId: uri.queryParameters['formId'],
    ),
    _ => hostPeopleScreenForUri(uri),
  };
}

// keepalive: account-free: Host navigation is the app-wide route graph for the
// Host root.
@Riverpod(keepAlive: true)
GoRouter hostGoRouter(Ref ref) {
  final analytics = ref.read(appAnalyticsProvider);
  final keys = _HostNavigatorKeys();
  final refresh = appRouterRefresh(ref, isHostApp: true);

  final router = GoRouter(
    navigatorKey: keys.root,
    initialLocation: ref.watch(initialAppLocationProvider),
    refreshListenable: refresh,
    observers: [AnalyticsRouteObserver(analytics)],
    redirect: (context, state) => appRedirectFor(ref, state, isHostApp: true),
    errorBuilder: (context, state) =>
        const RouteNotFoundScreen(isHostApp: true),
    routes: [
      GoRoute(
        path: Routes.loadingScreen.path,
        name: Routes.loadingScreen.name,
        builder: (context, state) => const RouteLoadingScreen(isHostApp: true),
      ),
      GoRoute(
        path: Routes.startScreen.path,
        name: Routes.startScreen.name,
        builder: (context, state) => const HostSignInScreen(),
      ),
      GoRoute(
        path: Routes.authScreen.path,
        name: Routes.authScreen.name,
        builder: (context, state) => const HostSignInScreen(),
      ),
      _hostShellRoute(analytics, keys),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

List<HostWorkspaceDestination> _hostWorkspaceDestinationRoutes() => [
  // The event's location map and chat pages; consumer_router.dart declares
  // the same pages for the guest app.
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    contextualParent: (state) => _routeOrganizerQueryId(state) == null
        ? null
        : Routes.hostAppEventManageScreen,
    path: Routes.eventLocationMapScreen.path,
    name: Routes.eventLocationMapScreen.name,
    builder: (context, state) =>
        EventLocationMapRouteScreen(eventId: state.pathParameters['eventId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    contextualParent: (state) => _routeOrganizerQueryId(state) == null
        ? null
        : Routes.hostAppEventManageScreen,
    path: Routes.eventChatScreen.path,
    name: Routes.eventChatScreen.name,
    builder: (context, state) => EventChatScreen(
      key: ValueKey<String>('event-chat-${state.pathParameters['eventId']}'),
      eventId: state.pathParameters['eventId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.eventChatParticipantsScreen,
    path: Routes.eventParticipantProfileScreen.path,
    name: Routes.eventParticipantProfileScreen.name,
    builder: (context, state) => EventProfileScreen(
      eventId: state.pathParameters['eventId']!,
      participantUid: state.pathParameters['participantUid']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.eventChatScreen,
    path: Routes.eventChatParticipantsScreen.path,
    name: Routes.eventChatParticipantsScreen.name,
    builder: (context, state) =>
        EventChatParticipantsScreen(eventId: state.pathParameters['eventId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.eventChatScreen,
    path: Routes.eventProfileSharingScreen.path,
    name: Routes.eventProfileSharingScreen.name,
    builder: (context, state) =>
        EventProfileScreen(eventId: state.pathParameters['eventId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: Routes.hostNewMessageScreen.path,
    name: Routes.hostNewMessageScreen.name,
    builder: (context, state) => HostComposeScreen(
      organizerId: state.uri.queryParameters['organizerId'],
      eventId: state.uri.queryParameters['eventId'],
      audience: HostComposeAudience.values
          .where(
            (audience) =>
                audience.name == state.uri.queryParameters['audience'],
          )
          .firstOrNull,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventRosterScreen.path,
    name: Routes.hostEventRosterScreen.name,
    builder: (context, state) => DoorScreen(
      eventId: state.pathParameters['eventId']!,
      initialEvent: routeEventExtra(state),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventPublicationScreen.path,
    name: Routes.hostEventPublicationScreen.name,
    builder: (context, state) =>
        HostEventPublishScreen(request: _eventRequest(state)),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventPlanScreen.path,
    name: Routes.hostEventPlanScreen.name,
    builder: (context, state) =>
        HostEventPlanScreen(request: _eventRequest(state)),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventShareScreen.path,
    name: Routes.hostEventShareScreen.name,
    builder: (context, state) =>
        HostEventShareScreen(request: _eventRequest(state)),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventGuestSourcesScreen.path,
    name: Routes.hostEventGuestSourcesScreen.name,
    builder: (context, state) =>
        HostEventGuestSourcesScreen(request: _eventRequest(state)),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventCloseOutScreen.path,
    name: Routes.hostEventCloseOutScreen.name,
    builder: (context, state) =>
        HostEventCloseOutScreen(request: _eventRequest(state)),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventDoorAccessScreen.path,
    name: Routes.hostEventDoorAccessScreen.name,
    builder: (context, state) =>
        HostEventDoorScreen(request: _eventRequest(state)),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostEventReviewsScreen.path,
    name: Routes.hostEventReviewsScreen.name,
    builder: (context, state) => HostEventReviewsScreen(
      eventId: state.pathParameters['eventId']!,
      eventTitle: routeEventExtra(state)?.title,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostFormResponseDetailScreen,
    audienceView: HostAudienceView.responses,
    path: Routes.hostResponseOfferScreen.path,
    name: Routes.hostResponseOfferScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostOfferScreen(
        organizerId: organizerId,
        responseId: state.pathParameters['responseId']!,
        recipientLabel: state.uri.queryParameters['recipientLabel'],
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    contextualParent: (state) =>
        state.uri.queryParameters['_parentQueryFormId'] == null
        ? Routes.hostResponseOfferScreen
        : Routes.hostResponseQueryOfferScreen,
    audienceView: HostAudienceView.responses,
    path: Routes.hostResponseOfferReviewScreen.path,
    name: Routes.hostResponseOfferReviewScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostResponseScreen(
        organizerId: organizerId,
        responseId: state.pathParameters['responseId']!,
        returnToOffer: true,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostResponseOfferScreen,
    audienceView: HostAudienceView.responses,
    path: Routes.hostResponseOfferPreferencesScreen.path,
    name: Routes.hostResponseOfferPreferencesScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostOfferSettingsScreen(
        organizerId: organizerId,
        eventId: state.pathParameters['eventId']!,
        onBack: () => hostWorkspaceBack(
          context,
          fallback: state.uri
              .replace(
                path: Routes.hostResponseOfferScreen.path.replaceAll(
                  ':responseId',
                  Uri.encodeComponent(state.pathParameters['responseId']!),
                ),
              )
              .toString(),
        ),
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostResponseQueryOfferScreen,
    audienceView: HostAudienceView.forms,
    path: Routes.hostResponseQueryOfferPreferencesScreen.path,
    name: Routes.hostResponseQueryOfferPreferencesScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostOfferSettingsScreen(
        organizerId: organizerId,
        eventId: state.pathParameters['eventId']!,
        onBack: () => hostWorkspaceBack(
          context,
          fallback: state.uri
              .replace(
                path: Routes.hostResponseQueryOfferScreen.path.replaceAll(
                  ':formId',
                  Uri.encodeComponent(state.pathParameters['formId']!),
                ),
              )
              .toString(),
        ),
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostFormBuilderScreen,
    audienceView: HostAudienceView.forms,
    path: Routes.hostResponseQueryOfferScreen.path,
    name: Routes.hostResponseQueryOfferScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostOfferScreen.query(
        organizerId: organizerId,
        formId: state.pathParameters['formId']!,
        query: routeExtraOf<HostResponseQueryController>(state),
      ),
    ),
  ),

  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    path: Routes.hostHomeScreen.path,
    name: Routes.hostHomeScreen.name,
    redirect: (context, state) => hostHomeLegacyRedirect(),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    path: Routes.hostOperatorEventScreen.path,
    name: Routes.hostOperatorEventScreen.name,
    redirect: _operatorEventUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    path: Routes.hostStartScreen.path,
    name: Routes.hostStartScreen.name,
    builder: (context, state) => const HostStartScreen(),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    path: Routes.hostWorkScreen.path,
    name: Routes.hostWorkScreen.name,
    builder: (context, state) => const StaffAssignmentsScreen(),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkScreen,
    path: Routes.hostWorkEventScreen.path,
    name: Routes.hostWorkEventScreen.name,
    builder: (context, state) => StaffEventScreen(
      eventId: state.pathParameters['eventId']!,
      door: state.uri.queryParameters['view'] == 'door',
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkScreen,
    path: Routes.hostWorkProgramScreen.path,
    name: Routes.hostWorkProgramScreen.name,
    builder: (context, state) => StaffJobsScreen(
      programId: state.pathParameters['programId']!,
      inviteId: state.uri.queryParameters['invite'],
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkArrivalsScreen.path,
    name: Routes.hostWorkArrivalsScreen.name,
    builder: (context, state) => StaffArrivalsScreen(
      programId: state.pathParameters['programId']!,
      pickupPointId: state.pathParameters['pickupPointId'],
      stationLabel: state.uri.queryParameters['station'] ?? 'Arrivals',
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkDispatchScreen.path,
    name: Routes.hostWorkDispatchScreen.name,
    builder: (context, state) => StaffDispatchScreen(
      programId: state.pathParameters['programId']!,
      pickupPointId: state.pathParameters['pickupPointId']!,
      stationLabel: state.uri.queryParameters['station'] ?? 'Dispatch',
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkHotelScreen.path,
    name: Routes.hostWorkHotelScreen.name,
    builder: (context, state) => staffHotelScreenForUri(
      state.pathParameters['programId']!,
      state.pathParameters['hotelId']!,
      state.uri,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkHotelScreen,
    path: Routes.hostWorkHotelRoomsScreen.path,
    name: Routes.hostWorkHotelRoomsScreen.name,
    builder: (context, state) => ProgramHotelRoomsScreen(
      programId: state.pathParameters['programId']!,
      hotelId: state.pathParameters['hotelId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkDoorScreen.path,
    name: Routes.hostWorkDoorScreen.name,
    builder: (context, state) => StaffDoorScreen(
      programId: state.pathParameters['programId']!,
      functionId: state.pathParameters['functionId']!,
      functionName: state.uri.queryParameters['function'],
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkNowScreen.path,
    name: Routes.hostWorkNowScreen.name,
    builder: (context, state) =>
        StaffLeadScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkAttentionScreen.path,
    name: Routes.hostWorkAttentionScreen.name,
    builder: (context, state) =>
        StaffAlertsScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkTripsScreen.path,
    name: Routes.hostWorkTripsScreen.name,
    builder: (context, state) =>
        HostProgramTripsScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkGuestsScreen.path,
    name: Routes.hostWorkGuestsScreen.name,
    builder: (context, state) =>
        StaffGuestsScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkPhoneImportScreen.path,
    name: Routes.hostWorkPhoneImportScreen.name,
    builder: (context, state) =>
        PhoneImportScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkImportScreen.path,
    name: Routes.hostWorkImportScreen.name,
    builder: (context, state) =>
        HostProgramImportScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkAttendanceReportScreen.path,
    name: Routes.hostWorkAttendanceReportScreen.name,
    builder: (context, state) => HostProgramAttendanceScreen(
      programId: state.pathParameters['programId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostWorkProgramScreen,
    path: Routes.hostWorkCountsScreen.path,
    name: Routes.hostWorkCountsScreen.name,
    builder: (context, state) =>
        HostProgramShareScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostProgramsScreen.path,
    name: Routes.hostProgramsScreen.name,
    redirect: (context, state) => hostProgramsHomeOrganizer(state.uri) == null
        ? hostProgramsLegacyRedirect(state.uri)
        : null,
    builder: (context, state) => HostProgramsHomeScreen(
      organizerId: hostProgramsHomeOrganizer(state.uri)!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostCreateProgramScreen.path,
    name: Routes.hostCreateProgramScreen.name,
    builder: (context, state) => HostProgramCreateScreen(
      organizerId: state.pathParameters['organizerId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostProgramWorkspaceScreen,
    path: Routes.hostProgramLodgingScreen.path,
    name: Routes.hostProgramLodgingScreen.name,
    builder: (context, state) =>
        HostProgramRoomsScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostProgramWorkspaceScreen.path,
    name: Routes.hostProgramWorkspaceScreen.name,
    builder: (context, state) =>
        hostProgramScreenForUri(state.pathParameters['programId']!, state.uri),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostProgramWorkspaceScreen,
    path: Routes.hostProgramGuestsScreen.path,
    name: Routes.hostProgramGuestsScreen.name,
    redirect: (context, state) =>
        hostProgramViewRedirect(state, HostProgramView.guests),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostProgramWorkspaceScreen,
    path: Routes.hostProgramTeamScreen.path,
    name: Routes.hostProgramTeamScreen.name,
    redirect: (context, state) =>
        hostProgramViewRedirect(state, HostProgramView.team),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostProgramWorkspaceScreen,
    path: Routes.hostProgramImportScreen.path,
    name: Routes.hostProgramImportScreen.name,
    builder: (context, state) =>
        HostProgramImportScreen(programId: state.pathParameters['programId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostProgramWorkspaceScreen,
    path: Routes.hostProgramMomentsScreen.path,
    name: Routes.hostProgramMomentsScreen.name,
    builder: (context, state) => OrganizerMomentsScreen(
      scope: _programMomentScope(state),
      scopeTitle: state.uri.queryParameters['title'],
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerMessagingScreen.path,
    name: Routes.hostOrganizerMessagingScreen.name,
    builder: (context, state) => OrganizerMessagingScreen(
      organizerId: state.pathParameters['organizerId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostOrganizerEventDefaultsScreen.path,
    name: Routes.hostOrganizerEventDefaultsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostEventDefaultsScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostOrganizerLiveGuideScreen.path,
    name: Routes.hostOrganizerLiveGuideScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          OrganizerLiveGuideScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerTeamScreen.path,
    name: Routes.hostOrganizerTeamScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          OrganizerTeamScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    parent: Routes.hostOrganizerTeamScreen,
    path: Routes.hostOrganizerInviteScreen.path,
    name: Routes.hostOrganizerInviteScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          OrganizerInviteScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    parent: Routes.hostOrganizerTeamScreen,
    path: Routes.hostOrganizerHostAccessScreen.path,
    name: Routes.hostOrganizerHostAccessScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => OrganizerHostAccessScreen(
        organizerId: organizerId,
        hostId: state.pathParameters['hostId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    parent: Routes.hostOrganizerHostAccessScreen,
    path: Routes.hostOrganizerHostAgentsScreen.path,
    name: Routes.hostOrganizerHostAgentsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => OrganizerHostAgentsScreen(
        organizerId: organizerId,
        hostId: state.pathParameters['hostId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerPaymentsScreen.path,
    name: Routes.hostOrganizerPaymentsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          OrganizerPaymentsScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerBillScreen.path,
    name: Routes.hostOrganizerBillScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          OrganizerBillScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerSalesScreen.path,
    name: Routes.hostOrganizerSalesScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostSalesScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: '/host/organizers/audience',
    redirect: (context, state) => hostAudiencePageRedirect(state.uri),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerReviewsScreen.path,
    name: Routes.hostOrganizerReviewsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostReviewsScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerMembershipsScreen.path,
    name: Routes.hostOrganizerMembershipsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          OrganizerMembershipsScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizersScreen.path,
    name: Routes.hostOrganizersScreen.name,
    redirect: (context, state) => hostOrganizerIndexRedirect(state.uri),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostCreateOrganizerScreen.path,
    name: Routes.hostCreateOrganizerScreen.name,
    builder: (context, state) => const HostCreateOrganizerScreen(),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.hostOrganizerDetailScreen.path,
    name: Routes.hostOrganizerDetailScreen.name,
    builder: (context, state) => OrganizerDetailScreen(
      organizerId: state.pathParameters['organizerId']!,
      initialOrganizer: routeOrganizerExtra(state),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostCreateEventScreen.path,
    name: Routes.hostCreateEventScreen.name,
    builder: (context, state) {
      final extra = state.extra;
      return CreateRouteScreen(
        organizerId: state.pathParameters['organizerId']!,
        arguments: switch (extra) {
          final HostCreateEventRouteArguments arguments => arguments,
          final Organizer organizer => HostCreateEventRouteArguments(
            initialOrganizer: organizer,
          ),
          _ => const HostCreateEventRouteArguments(),
        },
      );
    },
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    path: Routes.hostEventRehearsalStartScreen.path,
    name: Routes.hostEventRehearsalStartScreen.name,
    builder: (context, state) => HostEventRehearsalStartScreen(
      organizerId: state.pathParameters['organizerId']!,
      sourceEventId: state.uri.queryParameters['eventId'],
      startFromOrganizerDefaults:
          state.uri.queryParameters['source'] == 'custom',
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostEventRehearsalStartScreen,
    path: Routes.hostEventRehearsalScreen.path,
    name: Routes.hostEventRehearsalScreen.name,
    builder: (context, state) => HostRehearsalScreen(
      organizerId: state.pathParameters['organizerId']!,
      sessionId: state.pathParameters['sessionId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostEventRehearsalScreen,
    path: Routes.hostEventRehearsalPracticeScreen.path,
    name: Routes.hostEventRehearsalPracticeScreen.name,
    builder: (context, state) => HostRehearsalPracticeScreen(
      organizerId: state.pathParameters['organizerId']!,
      sessionId: state.pathParameters['sessionId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    parent: Routes.hostEventRehearsalPracticeScreen,
    path: Routes.hostEventRehearsalPracticeToolsScreen.path,
    name: Routes.hostEventRehearsalPracticeToolsScreen.name,
    builder: (context, state) => HostRehearsalPracticeToolsScreen(
      organizerId: state.pathParameters['organizerId']!,
      sessionId: state.pathParameters['sessionId']!,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostAppEventDetailScreen.path,
    name: Routes.hostAppEventDetailScreen.name,
    builder: (context, state) => _eventDetailScreen(state),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostAppEventManageScreen.path,
    name: Routes.hostAppEventManageScreen.name,
    // Every section resolves through hostEventRouteDestination: the rebuilt
    // workspace, guest lists, live console or report.
    builder: (context, state) => HostEventManageRouteScreen(
      organizerId: state.pathParameters['organizerId']!,
      eventId: state.pathParameters['eventId']!,
      initialEvent: routeEventExtra(state),
      initialSection: _hostManageSectionFromState(state),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostAppEditEventScreen.path,
    name: Routes.hostAppEditEventScreen.name,
    builder: (context, state) => EditEventRouteScreen(
      organizerId: state.pathParameters['organizerId']!,
      eventId: state.pathParameters['eventId']!,
      initialEvent: routeEventExtra(state),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostAppAttendanceSheet.path,
    name: Routes.hostAppAttendanceSheet.name,
    builder: (context, state) => HostEventManageRouteScreen(
      organizerId: state.pathParameters['organizerId']!,
      eventId: state.pathParameters['eventId']!,
      initialEvent: routeEventExtra(state),
      initialSection: HostEventManageSection.live,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    path: Routes.hostAppEventSuccessScreen.path,
    name: Routes.hostAppEventSuccessScreen.name,
    builder: (context, state) => HostEventManageRouteScreen(
      organizerId: state.pathParameters['organizerId']!,
      eventId: state.pathParameters['eventId']!,
      initialEvent: routeEventExtra(state),
      initialSection: _hostManageSectionFromState(state),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.events,
    parent: Routes.hostAppEventManageScreen,
    path: Routes.hostAppEventMomentsScreen.path,
    name: Routes.hostAppEventMomentsScreen.name,
    builder: (context, state) => OrganizerMomentsScreen(
      scope: _eventMomentScope(state),
      scopeTitle: routeEventExtra(state)?.title,
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: Routes.hostApplicationsScreen.path,
    name: Routes.hostApplicationsScreen.name,
    redirect: (context, state) => hostApplicationsLegacyRedirect(state.uri),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.responses,
    contextualParent: (state) =>
        state.uri.queryParameters.containsKey('_parentContactId')
        ? Routes.hostCustomerDetailScreen
        : null,
    path: Routes.hostApplicationDetailScreen.path,
    name: Routes.hostApplicationDetailScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostResponseScreen.application(
        organizerId: organizerId,
        applicationId: state.pathParameters['applicationId']!,
        queue: routeExtraOf<HostResponsesQueue>(state),
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.people,
    path: Routes.hostAddCustomerScreen.path,
    name: Routes.hostAddCustomerScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostAddPersonScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.audiences,
    path: Routes.hostCreateSavedAudienceScreen.path,
    name: Routes.hostCreateSavedAudienceScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostSavedGroupScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.audiences,
    path: Routes.hostSavedAudienceDetailScreen.path,
    name: Routes.hostSavedAudienceDetailScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostSavedGroupScreen(
        organizerId: organizerId,
        audienceId: state.pathParameters['audienceId'],
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormTemplatesScreen.path,
    name: Routes.hostFormTemplatesScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostFormNewScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.responses,
    contextualParent: (state) =>
        state.uri.queryParameters.containsKey('_parentContactId')
        ? Routes.hostCustomerDetailScreen
        : null,
    path: Routes.hostFormResponseDetailScreen.path,
    name: Routes.hostFormResponseDetailScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostResponseScreen(
        organizerId: organizerId,
        responseId: state.pathParameters['responseId']!,
        queue: routeExtraOf<HostResponsesQueue>(state),
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostFormBuilderScreen,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormPreviewScreen.path,
    name: Routes.hostFormPreviewScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostFormPreviewScreen(
        organizerId: organizerId,
        formId: state.pathParameters['formId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostFormBuilderScreen,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormShareScreen.path,
    name: Routes.hostFormShareScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostFormShareScreen(
        organizerId: organizerId,
        formId: state.pathParameters['formId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostFormBuilderScreen,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormAnalyticsScreen.path,
    name: Routes.hostFormAnalyticsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostResponsesScreen(
        organizerId: organizerId,
        formId: state.pathParameters['formId']!,
        initialView: HostResponsesView.results,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.people,
    path: Routes.hostAudienceAutomationsScreen.path,
    name: Routes.hostAudienceAutomationsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostAutomationsScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    parent: Routes.hostFormBuilderScreen,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormAutomationsScreen.path,
    name: Routes.hostFormAutomationsScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostFormAutomationsScreen(
        organizerId: organizerId,
        formId: state.pathParameters['formId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormBuilderScreen.path,
    name: Routes.hostFormBuilderScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => hostFormScreenForUri(
        state.uri,
        organizerId: organizerId,
        formId: state.pathParameters['formId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.people,
    path: Routes.hostPeopleDuplicatesScreen.path,
    name: Routes.hostPeopleDuplicatesScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) =>
          HostPeopleDuplicatesScreen(organizerId: organizerId),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.people,
    contextualParent: (state) =>
        state.uri.queryParameters.containsKey('_parentAudienceId')
        ? Routes.hostSavedAudienceDetailScreen
        : null,
    path: Routes.hostCustomerDetailScreen.path,
    name: Routes.hostCustomerDetailScreen.name,
    builder: hostOrganizerBuilder(
      (context, state, organizerId) => HostPersonScreen(
        organizerId: organizerId,
        contactId: state.pathParameters['contactId']!,
      ),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.people,
    path: Routes.hostCustomersLegacyScreen.path,
    name: Routes.hostCustomersLegacyScreen.name,
    redirect: (context, state) => hostCustomersLegacyRedirect(state.uri),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostCustomersLegacyScreen.path}/new',
    redirect: _customersUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostCustomersLegacyScreen.path}/audiences/new',
    redirect: _customersUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostCustomersLegacyScreen.path}/audiences/:audienceId',
    redirect: _customersUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostCustomersLegacyScreen.path}/applications',
    redirect: _customersUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path:
        '${Routes.hostCustomersLegacyScreen.path}/applications/:applicationId',
    redirect: _customersUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostCustomersLegacyScreen.path}/:contactId',
    redirect: _customersUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    audienceView: HostAudienceView.forms,
    path: Routes.hostFormsLegacyScreen.path,
    name: Routes.hostFormsLegacyScreen.name,
    redirect: (context, state) => hostFormsLegacyRedirect(state.uri),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/new',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/responses/:responseId',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/applications',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/applications/:applicationId',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/:formId/preview',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/:formId/share',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/:formId/analytics',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/:formId/automations',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: '${Routes.hostFormsLegacyScreen.path}/:formId',
    redirect: _formsUriRedirect,
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.today,
    path: Routes.hostTodayFocusScreen.path,
    name: Routes.hostTodayFocusScreen.name,
    // Today has no focus page any more; old links land on Today.
    redirect: (context, state) =>
        state.uri.replace(path: Routes.hostTodayScreen.path).toString(),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: Routes.publicProfileScreen.path,
    name: Routes.publicProfileScreen.name,
    builder: (context, state) => PublicProfileScreen(
      uid: state.pathParameters['uid']!,
      initialProfile: _routePublicProfileExtra(state),
    ),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.organizer,
    path: Routes.reviewReplyScreen.path,
    name: Routes.reviewReplyScreen.name,
    builder: (context, state) =>
        ReviewReplyScreen(reviewId: state.pathParameters['reviewId']!),
  ),
  HostWorkspaceDestination(
    root: HostWorkspaceRoot.people,
    path: Routes.hostChatScreen.path,
    name: Routes.hostChatScreen.name,
    builder: (context, state) => ChatScreen(
      // A page per chat: a draft to one person never opens in another's.
      key: ValueKey<String>('chat-${state.pathParameters['matchId']}'),
      matchId: state.pathParameters['matchId']!,
      otherProfile: _routePublicProfileExtra(state),
    ),
  ),
];

String _hostWorkspaceRouteLocation(GoRoute route, GoRouterState state) => state
    .uri
    .replace(
      path: route.path.replaceAllMapped(
        RegExp(r':([A-Za-z][A-Za-z0-9]*)'),
        (match) => Uri.encodeComponent(state.pathParameters[match[1]]!),
      ),
    )
    .toString();

@visibleForTesting
StatefulShellRoute hostWorkspaceRouteGraph(AppAnalytics analytics) =>
    _hostShellRoute(analytics, _HostNavigatorKeys());

Uri _hostWorkspaceUri(Routes root, GoRouterState state) {
  return state.uri.replace(
    path: root.path,
    queryParameters: {
      ...state.uri.queryParameters,
      if (_routeOrganizerQueryId(state) == null &&
          state.pathParameters['organizerId'] != null)
        'organizerId': state.pathParameters['organizerId']!,
      if (root == Routes.hostAudienceScreen && state.uri.path != root.path)
        'view': state.uri.queryParameters.containsKey('_parentAudienceId')
            ? HostAudienceView.audiences.name
            : state.uri.queryParameters.containsKey('_parentContactId')
            ? HostAudienceView.people.name
            : (_hostWorkspaceDestinationRoutes()
                          // ShellRoute states have no leaf name. Resolve the
                          // same matched path used by workspace ancestry.
                          .where((route) => route.path == state.fullPath)
                          .firstOrNull
                          ?.audienceView ??
                      HostAudienceView.people)
                  .name,
    },
  );
}

List<GoRoute> _hostWorkspaceRootRecipes() => [
  GoRoute(
    path: Routes.hostTodayScreen.path,
    name: Routes.hostTodayScreen.name,
    builder: (context, state) => HostWorkspaceIndexScreen.route(
      root: Routes.hostTodayScreen,
      state: state,
    ),
  ),
  GoRoute(
    path: Routes.hostEventsScreen.path,
    name: Routes.hostEventsScreen.name,
    builder: (context, state) => HostWorkspaceIndexScreen.route(
      root: Routes.hostEventsScreen,
      state: state,
    ),
  ),
  GoRoute(
    path: Routes.hostAudienceScreen.path,
    name: Routes.hostAudienceScreen.name,
    redirect: (context, state) => hostAudienceRecordRedirect(state.uri),
    builder: (context, state) => HostWorkspaceIndexScreen.route(
      root: Routes.hostAudienceScreen,
      state: state,
    ),
  ),
  GoRoute(
    path: Routes.hostInboxScreen.path,
    name: Routes.hostInboxScreen.name,
    redirect: (context, state) => hostInboxRedirect(state.uri),
    builder: (context, state) => HostWorkspaceIndexScreen.route(
      root: Routes.hostInboxScreen,
      state: state,
    ),
  ),
  GoRoute(
    path: Routes.hostOrganizerScreen.path,
    name: Routes.hostOrganizerScreen.name,
    redirect: _organizerAudienceUriRedirect,
    builder: (context, state) => HostWorkspaceIndexScreen.route(
      root: Routes.hostOrganizerScreen,
      state: state,
    ),
  ),
];

StatefulShellRoute _hostShellRoute(
  AppAnalytics analytics,
  _HostNavigatorKeys keys,
) {
  final roots = _hostWorkspaceRootRecipes();
  final routes = _hostWorkspaceDestinationRoutes();

  ShellRoute workspaceRoute(Routes root, GoRoute rootRoute) => ShellRoute(
    builder: (context, state, child) {
      final selected = routes
          .where((route) => route.path == state.fullPath)
          .firstOrNull;
      final lineage = hostWorkspaceAncestors(routes, selected, state);
      final parent = lineage.lastOrNull;
      final uri = _hostWorkspaceUri(root, state);
      final index = rootRoute.builder!(context, state);
      return HostWorkspaceRouteLayout(
        index: index,
        navigator: child,
        selectedRoute: selected?.name,
        selectedContentId: selected == null
            ? null
            : hostWorkspaceContentId(
                selected.name!,
                selected.path,
                state.pathParameters,
              ),
        ancestors: [
          for (final ancestor in lineage)
            CatchWorkspacePane(
              id: ancestor.name!,
              child: CatchWorkspaceBackScope(
                onBack: () => context.go(
                  hostWorkspaceParentLocation(routes, ancestor, state, uri),
                ),
                child: ancestor.builder!(
                  context,
                  hostWorkspaceAncestorState(context, ancestor, state),
                ),
              ),
            ),
        ],
        hasPageBeneath: _hasPageBeneath(
          GoRouter.of(context).routerDelegate.currentConfiguration.matches,
        ),
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(
              parent == null
                  ? hostWorkspaceIndexUri(uri).toString()
                  : _hostWorkspaceRouteLocation(
                      parent,
                      hostWorkspaceAncestorState(context, parent, state),
                    ),
            );
          }
        },
      );
    },
    routes: [rootRoute, ...routes.where((route) => route.index == root)],
  );
  List<ShellRoute> indexRoutes(HostWorkspaceRoot root) => [
    for (final index in root.indexes)
      workspaceRoute(
        index,
        roots.where((route) => route.name == index.name).single,
      ),
  ];
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) => HostShellScreen(
      navigationShell: navigationShell,
      requestedOrganizerId:
          _routeOrganizerQueryId(state) ?? state.pathParameters['organizerId'],
    ),
    // One branch per HostWorkspaceRoot, in its order; each mounts one
    // workspace per index route.
    branches: [
      StatefulShellBranch(
        navigatorKey: keys.hostToday,
        observers: [AnalyticsRouteObserver(analytics)],
        routes: indexRoutes(HostWorkspaceRoot.today),
      ),
      StatefulShellBranch(
        navigatorKey: keys.hostEvents,
        observers: [AnalyticsRouteObserver(analytics)],
        routes: indexRoutes(HostWorkspaceRoot.events),
      ),
      StatefulShellBranch(
        navigatorKey: keys.hostPeople,
        observers: [AnalyticsRouteObserver(analytics)],
        routes: indexRoutes(HostWorkspaceRoot.people),
      ),
      StatefulShellBranch(
        navigatorKey: keys.hostOrganizer,
        observers: [AnalyticsRouteObserver(analytics)],
        routes: indexRoutes(HostWorkspaceRoot.organizer),
      ),
    ],
  );
}

/// Whether the top page lies over another. The router's own `canPop` asks its
/// Navigators, which still hold the last pages while these ones build.
bool _hasPageBeneath(List<RouteMatchBase> matches) =>
    matches.length > 1 ||
    switch (matches.lastOrNull) {
      ShellRouteMatch(:final matches) => _hasPageBeneath(matches),
      _ => false,
    };

EventDetailScreen _eventDetailScreen(GoRouterState state) {
  final extra = eventDetailRouteExtra(state);
  return EventDetailScreen(
    organizerId: state.pathParameters['organizerId']!,
    eventId: state.pathParameters['eventId']!,
    inviteCode: state.uri.queryParameters['invite'],
    inviteLinkId:
        state.uri.queryParameters['il'] ??
        state.uri.queryParameters['inviteLinkId'],
    initialEvent: extra.initialEvent,
    heroTag: extra.heroTag,
    attribution: extra.attribution,
  );
}
