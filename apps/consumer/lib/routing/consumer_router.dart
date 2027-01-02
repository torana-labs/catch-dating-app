import 'package:catch_consumer_app/auth/auth_screen.dart';
import 'package:catch_consumer_app/calendar/calendar_screen.dart';
import 'package:catch_consumer_app/calendar/saved_events_screen.dart';
import 'package:catch_consumer_app/catches/event_recap_screen.dart';
import 'package:catch_consumer_app/catches/filters_screen.dart';
import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_invitation_screen.dart';
import 'package:catch_consumer_app/events/event_team_link_screen.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_consumer_app/explore/explore_screen.dart';
import 'package:catch_consumer_app/home/activity_screen.dart';
import 'package:catch_consumer_app/home/dashboard_screen.dart';
import 'package:catch_consumer_app/launch_access/launch_access_application_screen.dart';
import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_consumer_app/onboarding/onboarding_screen.dart';
import 'package:catch_consumer_app/payments/payment_confirmation_screen.dart';
import 'package:catch_consumer_app/payments/payment_history_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_screen.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_screen.dart';
import 'package:catch_consumer_app/profile/form_profile_review_screen.dart';
import 'package:catch_consumer_app/profile/form_profiles_screen.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/profile_screen.dart';
import 'package:catch_consumer_app/reviews/reviews_history_screen.dart';
import 'package:catch_consumer_app/routing/shell/consumer_tab_layout.dart';
import 'package:catch_consumer_app/settings/blocked_people_screen.dart';
import 'package:catch_consumer_app/settings/messaging_permissions_screen.dart';
import 'package:catch_consumer_app/settings/settings_screen.dart';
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
import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'consumer_router.g.dart';
part 'detail_route_pages.dart';

// The guest app's route table. check_route_inventory.mjs allows GoRoute only
// here and in host_router.dart, so a page both apps mount is declared in each.

// keepalive: account-free: GoRouter is the app-wide navigation graph and owns
// route refresh listeners for auth/update state.
@Riverpod(keepAlive: true)
GoRouter consumerGoRouter(Ref ref) {
  final analytics = ref.read(appAnalyticsProvider);
  final keys = _ConsumerNavigatorKeys();
  final refresh = appRouterRefresh(ref, isHostApp: false);

  final router = GoRouter(
    navigatorKey: keys.root,
    initialLocation: ref.watch(initialAppLocationProvider),
    refreshListenable: refresh,
    observers: [AnalyticsRouteObserver(analytics)],
    redirect: (context, state) => appRedirectFor(ref, state, isHostApp: false),
    errorBuilder: (context, state) =>
        const RouteNotFoundScreen(isHostApp: false),
    routes: [
      GoRoute(
        path: Routes.loadingScreen.path,
        name: Routes.loadingScreen.name,
        builder: (context, state) => const RouteLoadingScreen(isHostApp: false),
      ),
      GoRoute(
        path: Routes.startScreen.path,
        name: Routes.startScreen.name,
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: Routes.authScreen.path,
        name: Routes.authScreen.name,
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: Routes.crossPathsInvitationScreen.path,
        name: Routes.crossPathsInvitationScreen.name,
        builder: (context, state) => CrossPathsInvitationScreen(
          invitationId: state.pathParameters['invitationId']!,
        ),
      ),
      GoRoute(
        path: Routes.onboardingScreen.path,
        name: Routes.onboardingScreen.name,
        builder: (context, state) => OnboardingScreen(
          eventRequirements:
              state.uri.queryParameters[onboardingIntentQueryParam] ==
                  completeProfileIntent
              ? eventRequirementsFromUri(state.uri)
              : null,
          profileCompletionOnly:
              state.uri.queryParameters[onboardingIntentQueryParam] ==
              completeProfileIntent,
          completionReason: profileCompletionReasonFromUri(state.uri),
        ),
      ),
      GoRoute(
        path: Routes.calendarScreen.path,
        name: Routes.calendarScreen.name,
        builder: (context, state) => const CalendarScreen(),
      ),
      GoRoute(
        path: Routes.calendarEventDetailScreen.path,
        name: Routes.calendarEventDetailScreen.name,
        builder: (context, state) => _eventDetailScreen(state),
      ),
      GoRoute(
        path: Routes.savedEventsScreen.path,
        name: Routes.savedEventsScreen.name,
        builder: (context, state) => const SavedEventsScreen(),
      ),
      GoRoute(
        path: Routes.savedEventDetailScreen.path,
        name: Routes.savedEventDetailScreen.name,
        builder: (context, state) => _eventDetailScreen(state),
      ),
      GoRoute(
        path: Routes.filtersScreen.path,
        name: Routes.filtersScreen.name,
        builder: (context, state) => const FiltersScreen(),
      ),
      GoRoute(
        path: Routes.swipeHubScreen.path,
        name: Routes.swipeHubScreen.name,
        redirect: (context, state) => Routes.dashboardScreen.path,
      ),
      GoRoute(
        path: Routes.dashboardEventDetailScreen.path,
        name: Routes.dashboardEventDetailScreen.name,
        builder: (context, state) => _eventDetailScreen(state),
      ),
      GoRoute(
        path: Routes.paymentHistoryScreen.path,
        name: Routes.paymentHistoryScreen.name,
        builder: (context, state) => const PaymentHistoryScreen(),
      ),
      GoRoute(
        path: Routes.myMembershipsScreen.path,
        name: Routes.myMembershipsScreen.name,
        builder: (context, state) => const MyMembershipsScreen(),
      ),
      GoRoute(
        path: Routes.reviewsHistoryScreen.path,
        name: Routes.reviewsHistoryScreen.name,
        builder: (context, state) => const ReviewsHistoryScreen(),
      ),
      GoRoute(
        path: Routes.paymentConfirmationScreen.path,
        name: Routes.paymentConfirmationScreen.name,
        // The receipt rides only in memory, so a restored or typed link has
        // none; it lands on Payment history, which lists every receipt.
        redirect: (context, state) =>
            routeExtraOf<PaymentConfirmationData>(state) == null
            ? Routes.paymentHistoryScreen.path
            : null,
        // The redirect above means a receipt is always here.
        builder: (context, state) => PaymentConfirmationScreen(
          data: routeExtraOf<PaymentConfirmationData>(state)!,
        ),
      ),
      GoRoute(
        path: Routes.paymentReturnScreen.path,
        name: Routes.paymentReturnScreen.name,
        builder: (context, state) => PaymentReturnScreen(
          eventId: state.pathParameters['eventId']!,
          paymentId: paymentIdFromReturnLink(state.uri),
        ),
      ),
      GoRoute(
        path: Routes.myMembershipsLinkScreen.path,
        name: Routes.myMembershipsLinkScreen.name,
        // The app-wide redirect runs first, so a signed-out cold open keeps
        // this link through sign-in. `m` names the membership the reminder
        // is about; Your memberships lists them all, and can scroll to that
        // one later.
        redirect: (context, state) => Routes.myMembershipsScreen.path,
      ),
      GoRoute(
        path: Routes.eventTeamLinkScreen.path,
        name: Routes.eventTeamLinkScreen.name,
        builder: (context, state) => EventTeamLinkScreen(
          eventId: state.pathParameters['eventId']!,
          entryId: state.uri.queryParameters[AppDeepLinks.teamParam],
        ),
      ),
      ..._eventChatRoutes(),
      GoRoute(
        path: Routes.settingsScreen.path,
        name: Routes.settingsScreen.name,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: Routes.messagingPermissionsScreen.path,
        name: Routes.messagingPermissionsScreen.name,
        builder: (context, state) => const MessagingPermissionsScreen(),
      ),
      GoRoute(
        path: Routes.blockedPeopleScreen.path,
        name: Routes.blockedPeopleScreen.name,
        builder: (context, state) => const BlockedPeopleScreen(),
      ),
      GoRoute(
        path: Routes.launchAccessScreen.path,
        name: Routes.launchAccessScreen.name,
        builder: (context, state) => const LaunchAccessApplicationScreen(),
      ),
      GoRoute(
        path: Routes.reviewReplyScreen.path,
        name: Routes.reviewReplyScreen.name,
        builder: (context, state) =>
            ReviewReplyScreen(reviewId: state.pathParameters['reviewId']!),
      ),
      GoRoute(
        path: Routes.publicProfileScreen.path,
        name: Routes.publicProfileScreen.name,
        builder: (context, state) => PublicProfileScreen(
          uid: state.pathParameters['uid']!,
          initialProfile: switch (state.extra) {
            final PublicProfile p => p,
            _ => null,
          },
          onEditOwn: () => context.pushNamed(Routes.profileEditScreen.name),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ConsumerTabLayout(navigationShell: navigationShell),
        branches: [
          // ── Branch 0: Home / Dashboard ───────────────────────────────────
          StatefulShellBranch(
            navigatorKey: keys.dashboard,
            observers: [AnalyticsRouteObserver(analytics)],
            routes: [
              GoRoute(
                path: Routes.dashboardScreen.path,
                name: Routes.dashboardScreen.name,
                builder: (context, state) => const DashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'notifications',
                    name: Routes.notificationsScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => const ActivityScreen(),
                  ),
                  GoRoute(
                    path: 'catches/:eventId/recap',
                    name: Routes.eventRecapScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => EventRecapScreen(
                      eventId: state.pathParameters['eventId']!,
                    ),
                  ),
                  // The retired swipe deck's address; older links open
                  // the event's after-event screen instead.
                  GoRoute(
                    path: 'catches/:eventId',
                    name: Routes.swipeEventScreen.name,
                    parentNavigatorKey: keys.root,
                    redirect: (context, state) =>
                        Routes.eventRecapScreen.path.replaceFirst(
                          ':eventId',
                          state.pathParameters['eventId']!,
                        ),
                  ),
                ],
              ),
            ],
          ),

          // ── Branch 1: Explore ────────────────────────────────────────────
          StatefulShellBranch(
            navigatorKey: keys.explore,
            observers: [AnalyticsRouteObserver(analytics)],
            routes: [
              GoRoute(
                path: Routes.exploreScreen.path,
                name: Routes.exploreScreen.name,
                builder: (context, state) => const ExploreScreen(),
                routes: [
                  GoRoute(
                    path: 'map',
                    name: Routes.exploreMapScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => const ExploreMapScreen(),
                  ),
                  GoRoute(
                    path: ':organizerId',
                    name: Routes.organizerDetailScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => OrganizerDetailScreen(
                      organizerId: state.pathParameters['organizerId']!,
                      initialOrganizer: routeOrganizerExtra(state),
                    ),
                    routes: [
                      GoRoute(
                        path: 'events/:eventId',
                        name: Routes.eventDetailScreen.name,
                        parentNavigatorKey: keys.root,
                        builder: (context, state) => _eventDetailScreen(state),
                        routes: [
                          GoRoute(
                            path: 'companion',
                            name: Routes.eventSuccessCompanionScreen.name,
                            parentNavigatorKey: keys.root,
                            builder: (context, state) =>
                                EventSuccessCompanionRouteScreen(
                                  eventId: state.pathParameters['eventId']!,
                                  initialEvent: routeEventExtra(state),
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),

          // ── Branch 2: Chats ──────────────────────────────────────────────
          StatefulShellBranch(
            navigatorKey: keys.chats,
            observers: [AnalyticsRouteObserver(analytics)],
            routes: [
              GoRoute(
                path: Routes.matchesListScreen.path,
                name: Routes.matchesListScreen.name,
                builder: (context, state) => ChatsListScreen(
                  view: chatsViewFromName(state.uri.queryParameters['view']),
                ),
                routes: [
                  GoRoute(
                    path: ':matchId',
                    name: Routes.chatScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => ChatScreen(
                      // A page per chat: a draft to one person never opens in another's.
                      key: ValueKey<String>(
                        'chat-${state.pathParameters['matchId']}',
                      ),
                      matchId: state.pathParameters['matchId']!,
                      otherProfile: switch (state.extra) {
                        final PublicProfile p => p,
                        _ => null,
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ── Branch 3: Profile ────────────────────────────────────────────
          StatefulShellBranch(
            navigatorKey: keys.profile,
            observers: [AnalyticsRouteObserver(analytics)],
            routes: [
              GoRoute(
                path: Routes.profileScreen.path,
                name: Routes.profileScreen.name,
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    name: Routes.profileEditScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => const ProfileEditScreen(),
                  ),
                  GoRoute(
                    path: 'activity',
                    name: Routes.youActivityScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => const YouActivityScreen(),
                  ),
                  GoRoute(
                    path: 'forms',
                    name: Routes.formProfilesScreen.name,
                    parentNavigatorKey: keys.root,
                    builder: (context, state) => const FormProfilesScreen(),
                    routes: [
                      GoRoute(
                        path: ':responseId',
                        name: Routes.formProfileReviewScreen.name,
                        parentNavigatorKey: keys.root,
                        builder: (context, state) => FormProfileReviewScreen(
                          responseId: state.pathParameters['responseId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

/// The event's location map and chat pages. host_router.dart declares the
/// same pages as Host workspace destinations.
List<GoRoute> _eventChatRoutes() => [
  GoRoute(
    path: Routes.eventLocationMapScreen.path,
    name: Routes.eventLocationMapScreen.name,
    builder: (context, state) =>
        EventLocationMapRouteScreen(eventId: state.pathParameters['eventId']!),
  ),
  GoRoute(
    path: Routes.eventChatScreen.path,
    name: Routes.eventChatScreen.name,
    builder: (context, state) => EventChatScreen(
      key: ValueKey<String>('event-chat-${state.pathParameters['eventId']}'),
      eventId: state.pathParameters['eventId']!,
    ),
  ),
  GoRoute(
    path: Routes.eventParticipantProfileScreen.path,
    name: Routes.eventParticipantProfileScreen.name,
    builder: (context, state) => EventProfileScreen(
      eventId: state.pathParameters['eventId']!,
      participantUid: state.pathParameters['participantUid']!,
    ),
  ),
  GoRoute(
    path: Routes.eventChatParticipantsScreen.path,
    name: Routes.eventChatParticipantsScreen.name,
    builder: (context, state) =>
        EventChatParticipantsScreen(eventId: state.pathParameters['eventId']!),
  ),
  GoRoute(
    path: Routes.eventProfileSharingScreen.path,
    name: Routes.eventProfileSharingScreen.name,
    builder: (context, state) =>
        EventProfileScreen(eventId: state.pathParameters['eventId']!),
  ),
];

/// Navigator identity belongs to one [GoRouter] lifecycle. Keeping these keys
/// beside the provider instance prevents disposed test/app containers from
/// retaining navigators that block a fresh router from mounting.
class _ConsumerNavigatorKeys {
  final root = GlobalKey<NavigatorState>();
  final dashboard = GlobalKey<NavigatorState>();
  final explore = GlobalKey<NavigatorState>();
  final chats = GlobalKey<NavigatorState>();
  final profile = GlobalKey<NavigatorState>();
}
