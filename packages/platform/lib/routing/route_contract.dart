import 'package:catch_platform/app_config.dart';
import 'package:flutter/foundation.dart';

enum AppRouteAudience { shared, consumer, host }

enum Routes {
  loadingScreen('/loading', AppRouteAudience.shared),
  startScreen('/start', AppRouteAudience.shared),
  authScreen('/auth', AppRouteAudience.shared),
  onboardingScreen('/onboarding', AppRouteAudience.consumer),
  calendarScreen('/calendar', AppRouteAudience.consumer),
  calendarEventDetailScreen(
    '/calendar/organizers/:organizerId/events/:eventId',
    AppRouteAudience.consumer,
  ),
  savedEventsScreen('/saved-events', AppRouteAudience.consumer),
  savedEventDetailScreen(
    '/saved-events/organizers/:organizerId/events/:eventId',
    AppRouteAudience.consumer,
  ),
  filtersScreen('/filters', AppRouteAudience.consumer),
  dashboardEventDetailScreen(
    '/dashboard/organizers/:organizerId/events/:eventId',
    AppRouteAudience.consumer,
  ),
  eventChatScreen('/events/:eventId/chat', AppRouteAudience.shared),
  eventProfileSharingScreen(
    '/events/:eventId/chat/profile',
    AppRouteAudience.shared,
  ),
  eventChatParticipantsScreen(
    '/events/:eventId/chat/people',
    AppRouteAudience.shared,
  ),
  eventParticipantProfileScreen(
    '/events/:eventId/chat/people/:participantUid',
    AppRouteAudience.shared,
  ),
  eventLocationMapScreen('/events/:eventId/location', AppRouteAudience.shared),
  dashboardScreen('/', AppRouteAudience.consumer),
  notificationsScreen('/notifications', AppRouteAudience.consumer),
  crossPathsInvitationScreen(
    '/cross-paths/invitations/:invitationId',
    AppRouteAudience.consumer,
  ),
  exploreScreen('/organizers', AppRouteAudience.consumer),
  exploreMapScreen('/organizers/map', AppRouteAudience.consumer),
  organizerDetailScreen('/organizers/:organizerId', AppRouteAudience.consumer),
  eventDetailScreen(
    '/organizers/:organizerId/events/:eventId',
    AppRouteAudience.consumer,
  ),
  eventSuccessCompanionScreen(
    '/organizers/:organizerId/events/:eventId/companion',
    AppRouteAudience.consumer,
  ),
  swipeHubScreen('/catches', AppRouteAudience.consumer),
  swipeEventScreen('/catches/:eventId', AppRouteAudience.consumer),
  eventRecapScreen('/catches/:eventId/recap', AppRouteAudience.consumer),
  matchesListScreen('/chats', AppRouteAudience.consumer),
  chatScreen('/chats/:matchId', AppRouteAudience.consumer),
  profileScreen('/you', AppRouteAudience.consumer),
  profileEditScreen('/you/edit', AppRouteAudience.consumer),
  youActivityScreen('/you/activity', AppRouteAudience.consumer),
  formProfilesScreen('/you/forms', AppRouteAudience.consumer),
  formProfileReviewScreen('/you/forms/:responseId', AppRouteAudience.consumer),
  reviewsHistoryScreen('/you/reviews', AppRouteAudience.consumer),
  publicProfileScreen('/profiles/:uid', AppRouteAudience.shared),
  reviewReplyScreen('/reviews/:reviewId/reply', AppRouteAudience.shared),
  settingsScreen('/settings', AppRouteAudience.consumer),
  messagingPermissionsScreen('/settings/whatsapp', AppRouteAudience.consumer),
  blockedPeopleScreen('/settings/blocked', AppRouteAudience.consumer),
  launchAccessScreen('/settings/launch-access', AppRouteAudience.consumer),
  paymentHistoryScreen('/payment-history', AppRouteAudience.consumer),
  myMembershipsScreen('/memberships', AppRouteAudience.consumer),
  paymentConfirmationScreen('/payment-confirmation', AppRouteAudience.consumer),
  // Where a provider's hosted page returns a guest who paid in the app, with
  // `?payment=<paymentId>`. The app's own checkouts alone use it; the
  // website redirects it to `/booking/:eventId` for a guest without the app.
  paymentReturnScreen('/app/booking/:eventId', AppRouteAudience.consumer),
  // A prepaid membership renewal reminder links here, with
  // `?m=<membershipId>`; it redirects to Your memberships, where the member
  // renews. The website shows an open-the-app page for a member without it.
  myMembershipsLinkScreen('/app/memberships', AppRouteAudience.consumer),
  // The website's address for an event, which an invite to a pair or team
  // uses with `?team=<entryId>`. It names no organizer, so it reads the
  // event, then goes to its page.
  eventTeamLinkScreen('/events/:eventId', AppRouteAudience.consumer),
  hostHomeScreen('/host', AppRouteAudience.host),
  hostTodayScreen('/host/today', AppRouteAudience.host),
  hostStartScreen('/host/start', AppRouteAudience.host),
  hostTodayFocusScreen('/host/today/focus', AppRouteAudience.host),
  hostEventsScreen('/host/events', AppRouteAudience.host),
  hostAudienceScreen('/host/audience', AppRouteAudience.host),
  hostNewMessageScreen('/host/inbox/new', AppRouteAudience.host),
  hostEventRosterScreen(
    '/host/organizers/:organizerId/events/:eventId/guests',
    AppRouteAudience.host,
  ),
  hostEventPublicationScreen(
    '/host/organizers/:organizerId/events/:eventId/publication',
    AppRouteAudience.host,
  ),
  hostEventPlanScreen(
    '/host/organizers/:organizerId/events/:eventId/plan',
    AppRouteAudience.host,
  ),
  hostEventShareScreen(
    '/host/organizers/:organizerId/events/:eventId/share',
    AppRouteAudience.host,
  ),
  hostEventGuestSourcesScreen(
    '/host/organizers/:organizerId/events/:eventId/sources',
    AppRouteAudience.host,
  ),
  hostEventCloseOutScreen(
    '/host/organizers/:organizerId/events/:eventId/close-out',
    AppRouteAudience.host,
  ),
  hostEventDoorAccessScreen(
    '/host/organizers/:organizerId/events/:eventId/door-access',
    AppRouteAudience.host,
  ),
  hostEventReviewsScreen(
    '/host/organizers/:organizerId/events/:eventId/reviews',
    AppRouteAudience.host,
  ),
  hostResponseOfferScreen(
    '/host/audience/responses/:responseId/offer',
    AppRouteAudience.host,
  ),
  hostResponseOfferReviewScreen(
    '/host/audience/responses/:responseId/offer/review',
    AppRouteAudience.host,
  ),
  hostResponseOfferPreferencesScreen(
    '/host/audience/responses/:responseId/offers/:eventId/preferences',
    AppRouteAudience.host,
  ),
  hostResponseQueryOfferPreferencesScreen(
    '/host/audience/forms/:formId/query-offer/events/:eventId/preferences',
    AppRouteAudience.host,
  ),
  hostResponseQueryOfferScreen(
    '/host/audience/forms/:formId/query-offer',
    AppRouteAudience.host,
  ),
  hostAddCustomerScreen('/host/audience/people/new', AppRouteAudience.host),
  hostCreateSavedAudienceScreen(
    '/host/audience/audiences/new',
    AppRouteAudience.host,
  ),
  hostSavedAudienceDetailScreen(
    '/host/audience/audiences/:audienceId',
    AppRouteAudience.host,
  ),
  hostFormTemplatesScreen('/host/audience/forms/new', AppRouteAudience.host),
  hostFormResponseDetailScreen(
    '/host/audience/responses/:responseId',
    AppRouteAudience.host,
  ),
  hostFormBuilderScreen('/host/audience/forms/:formId', AppRouteAudience.host),
  hostFormPreviewScreen(
    '/host/audience/forms/:formId/preview',
    AppRouteAudience.host,
  ),
  hostFormShareScreen(
    '/host/audience/forms/:formId/share',
    AppRouteAudience.host,
  ),
  hostFormAnalyticsScreen(
    '/host/audience/forms/:formId/analytics',
    AppRouteAudience.host,
  ),
  hostAudienceAutomationsScreen(
    '/host/audience/automations',
    AppRouteAudience.host,
  ),
  hostFormAutomationsScreen(
    '/host/audience/forms/:formId/automations',
    AppRouteAudience.host,
  ),
  hostApplicationsScreen('/host/audience/applications', AppRouteAudience.host),
  hostApplicationDetailScreen(
    '/host/audience/applications/:applicationId',
    AppRouteAudience.host,
  ),
  hostPeopleDuplicatesScreen(
    '/host/audience/duplicates',
    AppRouteAudience.host,
  ),
  hostCustomerDetailScreen(
    '/host/audience/people/:contactId',
    AppRouteAudience.host,
  ),
  hostCustomersLegacyScreen('/host/customers', AppRouteAudience.host),
  hostFormsLegacyScreen('/host/forms', AppRouteAudience.host),
  hostOperatorEventScreen('/host/operator/:eventId', AppRouteAudience.host),
  hostWorkScreen('/host/work', AppRouteAudience.host),
  hostWorkEventScreen('/host/work/event/:eventId', AppRouteAudience.host),
  hostWorkProgramScreen('/host/work/:programId', AppRouteAudience.host),
  hostWorkArrivalsScreen(
    '/host/work/:programId/arrivals/:pickupPointId',
    AppRouteAudience.host,
  ),
  hostWorkDispatchScreen(
    '/host/work/:programId/dispatch/:pickupPointId',
    AppRouteAudience.host,
  ),
  hostWorkHotelScreen(
    '/host/work/:programId/hotel/:hotelId',
    AppRouteAudience.host,
  ),
  hostWorkHotelRoomsScreen(
    '/host/work/:programId/hotel/:hotelId/rooms',
    AppRouteAudience.host,
  ),
  hostWorkDoorScreen(
    '/host/work/:programId/door/:functionId',
    AppRouteAudience.host,
  ),
  hostWorkNowScreen('/host/work/:programId/now', AppRouteAudience.host),
  hostWorkAttentionScreen(
    '/host/work/:programId/attention',
    AppRouteAudience.host,
  ),
  hostWorkTripsScreen('/host/work/:programId/trips', AppRouteAudience.host),
  hostWorkGuestsScreen('/host/work/:programId/guests', AppRouteAudience.host),
  hostWorkImportScreen('/host/work/:programId/import', AppRouteAudience.host),
  hostWorkPhoneImportScreen(
    '/host/work/:programId/phone-import',
    AppRouteAudience.host,
  ),
  hostWorkAttendanceReportScreen(
    '/host/work/:programId/attendance',
    AppRouteAudience.host,
  ),
  hostWorkCountsScreen('/host/work/:programId/counts', AppRouteAudience.host),
  // Compatibility redirect for existing program-index links.
  hostProgramsScreen('/host/programs', AppRouteAudience.host),
  hostCreateProgramScreen(
    '/host/organizers/:organizerId/create-program',
    AppRouteAudience.host,
  ),
  hostProgramWorkspaceScreen(
    '/host/programs/:programId',
    AppRouteAudience.host,
  ),
  hostProgramLodgingScreen(
    '/host/programs/:programId/lodging',
    AppRouteAudience.host,
  ),
  hostProgramGuestsScreen(
    '/host/programs/:programId/guests',
    AppRouteAudience.host,
  ),
  hostProgramTeamScreen(
    '/host/programs/:programId/team',
    AppRouteAudience.host,
  ),
  hostProgramImportScreen(
    '/host/programs/:programId/import',
    AppRouteAudience.host,
  ),
  hostProgramMomentsScreen(
    '/host/programs/:programId/moments',
    AppRouteAudience.host,
  ),
  hostOrganizerScreen('/host/organizer', AppRouteAudience.host),
  hostOrganizerMessagingScreen(
    '/host/organizer/:organizerId/messaging',
    AppRouteAudience.host,
  ),
  hostOrganizersScreen('/host/organizers', AppRouteAudience.host),
  hostOrganizerEventDefaultsScreen(
    '/host/organizers/event-defaults',
    AppRouteAudience.host,
  ),
  hostOrganizerLiveGuideScreen(
    '/host/organizers/live-guide',
    AppRouteAudience.host,
  ),
  hostOrganizerTeamScreen('/host/organizers/team', AppRouteAudience.host),
  hostOrganizerInviteScreen(
    '/host/organizers/team/invite',
    AppRouteAudience.host,
  ),
  hostOrganizerHostAccessScreen(
    '/host/organizers/team/hosts/:hostId',
    AppRouteAudience.host,
  ),
  hostOrganizerHostAgentsScreen(
    '/host/organizers/team/hosts/:hostId/agents',
    AppRouteAudience.host,
  ),
  hostOrganizerPaymentsScreen(
    '/host/organizers/payments',
    AppRouteAudience.host,
  ),
  hostOrganizerBillScreen('/host/organizers/bill', AppRouteAudience.host),
  hostOrganizerSalesScreen('/host/organizers/sales', AppRouteAudience.host),
  hostOrganizerReviewsScreen('/host/organizers/reviews', AppRouteAudience.host),
  hostOrganizerMembershipsScreen(
    '/host/organizers/memberships',
    AppRouteAudience.host,
  ),
  hostOrganizerDetailScreen(
    '/host/organizers/:organizerId',
    AppRouteAudience.host,
  ),
  hostCreateOrganizerScreen(
    '/host/organizers/create-organizer',
    AppRouteAudience.host,
  ),
  hostCreateEventScreen(
    '/host/organizers/:organizerId/create-event',
    AppRouteAudience.host,
  ),
  hostEventRehearsalStartScreen(
    '/host/organizers/:organizerId/rehearsals/new',
    AppRouteAudience.host,
  ),
  hostEventRehearsalScreen(
    '/host/organizers/:organizerId/rehearsals/:sessionId',
    AppRouteAudience.host,
  ),
  hostEventRehearsalPracticeScreen(
    '/host/organizers/:organizerId/rehearsals/:sessionId/practice',
    AppRouteAudience.host,
  ),
  hostEventRehearsalPracticeToolsScreen(
    '/host/organizers/:organizerId/rehearsals/:sessionId/practice/tools',
    AppRouteAudience.host,
  ),
  hostAppEventDetailScreen(
    '/host/organizers/:organizerId/events/:eventId',
    AppRouteAudience.host,
  ),
  hostAppEventManageScreen(
    '/host/organizers/:organizerId/events/:eventId/manage',
    AppRouteAudience.host,
  ),
  hostAppEditEventScreen(
    '/host/organizers/:organizerId/events/:eventId/edit',
    AppRouteAudience.host,
  ),
  hostAppAttendanceSheet(
    '/host/organizers/:organizerId/events/:eventId/attendance',
    AppRouteAudience.host,
  ),
  hostAppEventSuccessScreen(
    '/host/organizers/:organizerId/events/:eventId/success',
    AppRouteAudience.host,
  ),
  hostAppEventMomentsScreen(
    '/host/organizers/:organizerId/events/:eventId/moments',
    AppRouteAudience.host,
  ),
  hostInboxScreen('/host/inbox', AppRouteAudience.host),
  hostChatScreen('/host/inbox/:matchId', AppRouteAudience.host);

  const Routes(this.path, this.audience);
  final String path;
  final AppRouteAudience audience;
}

@visibleForTesting
bool routeAvailableForAppRole(Routes route, AppRole role) {
  return switch (route.audience) {
    AppRouteAudience.shared => true,
    AppRouteAudience.consumer => !role.isHost,
    AppRouteAudience.host => role.isHost,
  };
}
