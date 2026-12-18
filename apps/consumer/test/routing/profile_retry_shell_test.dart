import 'dart:async';

import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/pages/frame/routing/router_frame.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _uid = 'guest-1';

/// A profile provider that emitted [previous], then failed and is retrying:
/// loading, with the error and the profile it still holds.
Future<AsyncValue<UserProfile?>> _retryingProfile(UserProfile previous) async {
  var pending = Completer<UserProfile?>();
  final provider = FutureProvider<UserProfile?>((ref) => pending.future);
  final container = ProviderContainer(retry: (_, _) => null);
  try {
    container.listen(provider, (_, _) {});
    pending.complete(previous);
    await container.read(provider.future);
    pending = Completer<UserProfile?>();
    container.invalidate(provider);
    final failed = container.read(provider.future);
    pending.completeError(StateError('profile unavailable'), StackTrace.empty);
    await expectLater(failed, throwsStateError);
    pending = Completer<UserProfile?>();
    container.invalidate(provider);
    final snapshot = container.read(provider);
    expect(
      (snapshot.isLoading, snapshot.hasError, snapshot.value),
      (true, true, previous),
    );
    return snapshot;
  } finally {
    container.dispose();
  }
}

/// The signed-in guest app on iOS. The profile stream emits the cached
/// profile, the server read then fails and Riverpod retries it. The tab shell
/// must stay mounted: a bounce through the loading route rebuilds the shell
/// page while its old page is still in its Cupertino transition, and both
/// pages then hold the StatefulNavigationShell's GlobalKey.
void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  String? redirect(AsyncValue<UserProfile?> profile, String location) {
    final uri = Uri.parse(location);
    return appRedirect(
      uidAsync: const AsyncData(_uid),
      userProfileAsync: profile,
      hasPendingAuthVerification: false,
      matchedLocation: uri.path,
      uri: uri,
    );
  }

  test('a retry that still holds the profile keeps the screen', () async {
    AppConfig.configureEntrypointRole(AppRole.consumer);
    final retrying = await _retryingProfile(buildSocialReadyUser(uid: _uid));
    for (final location in [
      Routes.dashboardScreen.path,
      Routes.paymentHistoryScreen.path,
    ]) {
      expect(redirect(retrying, location), isNull);
    }
  });

  test('a reload holding another account profile still waits', () async {
    AppConfig.configureEntrypointRole(AppRole.consumer);
    final otherAccount = await _retryingProfile(
      buildSocialReadyUser(uid: 'other-account'),
    );
    expect(
      Uri.parse(redirect(otherAccount, Routes.paymentHistoryScreen.path)!).path,
      Routes.loadingScreen.path,
    );
  });

  testWidgets('a profile retry keeps the signed-in tab shell mounted', (
    tester,
  ) async {
    AppConfig.configureEntrypointRole(AppRole.consumer);
    final ready = buildSocialReadyUser(uid: _uid);
    final retrying = (await tester.runAsync(() => _retryingProfile(ready)))!;
    final profile = ValueNotifier<AsyncValue<UserProfile?>>(AsyncData(ready));
    addTearDown(profile.dispose);

    final router = GoRouter(
      initialLocation: Routes.dashboardScreen.path,
      refreshListenable: profile,
      redirect: (context, state) => appRedirect(
        uidAsync: const AsyncData(_uid),
        userProfileAsync: profile.value,
        hasPendingAuthVerification: false,
        matchedLocation: state.matchedLocation,
        uri: state.uri,
      ),
      routes: [
        GoRoute(
          path: Routes.loadingScreen.path,
          builder: (context, state) => const Text('Loading'),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) => CatchAppShell(
            navigation: CatchTabBar<int>(
              key: const Key('tab-bar'),
              active: navigationShell.currentIndex,
              onChanged: navigationShell.goBranch,
              items: [
                CatchTabBarItem(id: 0, icon: CatchIcons.home, label: 'Home'),
                CatchTabBarItem(
                  id: 1,
                  icon: CatchIcons.search,
                  label: 'Explore',
                ),
              ],
            ),
            child: navigationShell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: Routes.dashboardScreen.path,
                  builder: (context, state) => const Text('Home tab'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: Routes.exploreScreen.path,
                  builder: (context, state) => const Text('Explore tab'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
        routerConfig: router,
      ),
    );
    await pumpFeatureUi(tester);
    final homeElement = tester.element(find.text('Home tab'));

    // The retry starts, then the cached profile arrives again mid-frame.
    profile.value = retrying;
    await tester.pump();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 16));
    profile.value = AsyncData(ready);
    await pumpFeatureUi(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Loading'), findsNothing);
    expect(find.byKey(const Key('tab-bar')), findsOneWidget);
    expect(tester.element(find.text('Home tab')), same(homeElement));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
