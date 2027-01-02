import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// A prepaid membership renewal reminder links
// `/app/memberships?m=<membershipId>` (#2717). Only `/app/...` addresses open
// the app; the consumer router sends this one to Your memberships, where the
// member renews.

const _link = '/app/memberships?m=hm_1';

void main() {
  group('the renewal reminder link', () {
    test('is a consumer route of its own, beside Your memberships', () {
      expect(Routes.myMembershipsLinkScreen.path, '/app/memberships');
      expect(
        Routes.myMembershipsLinkScreen.audience,
        AppRouteAudience.consumer,
      );
      expect(Routes.myMembershipsScreen.path, '/memberships');
    });

    for (final location in [
      _link,
      '/app/memberships/?m=hm_1',
      '/app/memberships',
    ]) {
      testWidgets('redirects $location to Your memberships', (tester) async {
        final shown = <Uri>[];
        final router = GoRouter(
          initialLocation: location,
          errorBuilder: (context, state) => throw StateError(location),
          routes: [
            GoRoute(
              path: Routes.myMembershipsLinkScreen.path,
              redirect: (context, state) => Routes.myMembershipsScreen.path,
            ),
            GoRoute(
              path: Routes.myMembershipsScreen.path,
              builder: (context, state) {
                shown.add(state.uri);
                return const SizedBox.shrink();
              },
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          WidgetsApp.router(
            routerConfig: router,
            color: const Color(0xFF000000),
          ),
        );
        await pumpFeatureUi(tester);
        expect(shown.map((uri) => uri.path).toSet(), {'/memberships'});
      });
    }

    test('Your memberships and other addresses are not the link route', () {
      final route = GoRoute(
        path: Routes.myMembershipsLinkScreen.path,
        redirect: (context, state) => Routes.myMembershipsScreen.path,
      );
      for (final location in [
        '/memberships',
        '/membership/renew?m=hm_1',
        '/app/membership?m=hm_1',
        '/app/booking/event-1',
      ]) {
        expect(route.matchPatternAsPrefix(location), isNull, reason: location);
      }
    });
  });

  group('a cold open keeps the link through sign-in', () {
    String? redirect(AsyncValue<String?> uid, AsyncValue<UserProfile?> user) =>
        appRedirect(
          uidAsync: uid,
          userProfileAsync: user,
          hasPendingAuthVerification: false,
          matchedLocation: Routes.myMembershipsLinkScreen.path,
          uri: Uri.parse(_link),
        );

    test('while auth loads, and when signed out', () {
      final loading = Uri.parse(
        redirect(const AsyncLoading(), const AsyncLoading())!,
      );
      expect(loading.path, Routes.loadingScreen.path);
      expect(loading.queryParameters[routeFromQueryParam], _link);
      final signedOut = Uri.parse(
        redirect(const AsyncData(null), const AsyncData(null))!,
      );
      expect(signedOut.path, Routes.startScreen.path);
      expect(signedOut.queryParameters[routeFromQueryParam], _link);
    });

    test('and resumes it once the member signs in', () {
      final resumed = appRedirect(
        uidAsync: const AsyncData('runner-1'),
        userProfileAsync: AsyncData(buildSocialReadyUser()),
        hasPendingAuthVerification: false,
        matchedLocation: Routes.startScreen.path,
        uri: Uri(
          path: Routes.startScreen.path,
          queryParameters: {routeFromQueryParam: _link},
        ),
      );
      expect(resumed, _link);
      expect(
        redirect(
          const AsyncData('runner-1'),
          AsyncData(buildSocialReadyUser()),
        ),
        isNull,
      );
    });
  });
}
