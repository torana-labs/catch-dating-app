import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/analytics_test_helpers.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// Pages the Host app used to push in place now open by name. Each link must
// land on its own route, not on a neighbor with a path parameter in the
// same place (for example `/host/organizers/:organizerId`).
void main() {
  testWidgets('each named page link resolves to its own route', (tester) async {
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
        appAnalyticsProvider.overrideWithValue(
          AppAnalytics(
            reporter: RecordingAnalyticsReporter(),
            shouldCollect: false,
          ),
        ),
        uidProvider.overrideWithValue(const AsyncData(null)),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(hostGoRouterProvider);

    const event = '/host/organizers/club-1/events/event-1';
    const rehearsal = '/host/organizers/club-1/rehearsals/session-1';
    final links = <String, Routes>{
      '$event/plan': Routes.hostEventPlanScreen,
      '$event/share': Routes.hostEventShareScreen,
      '$event/sources': Routes.hostEventGuestSourcesScreen,
      '$event/close-out': Routes.hostEventCloseOutScreen,
      '$event/door-access': Routes.hostEventDoorAccessScreen,
      '$event/reviews': Routes.hostEventReviewsScreen,
      '$rehearsal/practice': Routes.hostEventRehearsalPracticeScreen,
      '$rehearsal/practice/tools': Routes.hostEventRehearsalPracticeToolsScreen,
      '/host/organizers/audience?organizerId=club-1':
          Routes.hostOrganizerAudienceScreen,
      '/host/organizers/bill?organizerId=club-1':
          Routes.hostOrganizerBillScreen,
      '/host/organizers/event-policy?organizerId=club-1':
          Routes.hostOrganizerEventPolicyScreen,
      '/host/organizers/team/invite?organizerId=club-1':
          Routes.hostOrganizerInviteScreen,
      '/host/organizers/team/hosts/host-1?organizerId=club-1':
          Routes.hostOrganizerHostAccessScreen,
      '/host/organizers/team/hosts/host-1/agents?organizerId=club-1':
          Routes.hostOrganizerHostAgentsScreen,
      '/host/organizers/live-guide?organizerId=club-1':
          Routes.hostOrganizerLiveGuideScreen,
      // Its organizer is in the path, not a query parameter.
      '/host/organizer/club-1/messaging': Routes.hostOrganizerMessagingScreen,
    };
    for (final MapEntry(key: link, value: route) in links.entries) {
      final match = router.configuration.findMatch(Uri.parse(link));
      expect(match.isError, isFalse, reason: link);
      final leaf = match.last;
      expect(
        leaf.route,
        isA<GoRoute>().having((route) => route.name, 'name', route.name),
        reason: link,
      );
    }
  });
}
