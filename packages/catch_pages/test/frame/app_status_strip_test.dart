import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_discovery/actions/profile_location_initializer.dart';
import 'package:catch_pages/frame/app_router_root.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'shared app publishes offline once across root and pushed routes, then removes it on reconnect',
    (tester) async {
      final connectivity = StreamController<List<ConnectivityResult>>();
      addTearDown(connectivity.close);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const CatchScreen(
              topBar: CatchTopBar(
                variant: CatchTopBarVariant.tabHome,
                title: 'Today',
              ),
              body: Text('Root content'),
            ),
          ),
          GoRoute(
            path: '/detail',
            builder: (context, state) => const CatchScreen(
              topBar: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'Detail',
                back: CatchTopBarBack(),
              ),
              body: Text('Detail content'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      final routerProvider = Provider<GoRouter>((ref) => router);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConnectivityProvider.overrideWith((ref) => connectivity.stream),
            forceUpdateRequiredProvider.overrideWith(
              (ref) => const AsyncData(false),
            ),
            profileLocationInitializerProvider.overrideWith(
              _NoLocationInitializer.new,
            ),
          ],
          child: AppRouterRoot(routerProvider: routerProvider),
        ),
      );
      await tester.pump();
      connectivity.add([ConnectivityResult.none]);
      await tester.pump();
      await tester.pump();
      final offline = find.byKey(
        const ValueKey('status_strip.connectivity.offline'),
      );
      expect(offline, findsOneWidget);
      expect(find.byType(CatchNotice), findsNothing);
      expect(find.text("You're offline"), findsOneWidget);
      expect(
        tester
            .widget<CatchBanner>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is CatchBanner &&
                    widget.variant == CatchBannerVariant.statuses,
              ),
            )
            .statuses
            .single
            .actions,
        isEmpty,
      );

      unawaited(router.push<void>('/detail'));
      await pumpFeatureUi(tester);
      expect(offline, findsOneWidget);
      expect(
        tester.getTopLeft(offline).dy,
        tester.getBottomLeft(find.byType(CatchTopBar)).dy,
      );
      connectivity.add([ConnectivityResult.wifi]);
      await tester.pump();
      await tester.pump();
      expect(offline, findsNothing);
      expect(find.text('Detail content'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final says in [false, true]) {
    testWidgets(
      says
          ? 'a part that says it failed keeps the missing notice away'
          : 'a failure no part mentions is said once by the app',
      (tester) async {
        final broken = FutureProvider<int>(
          (ref) => Future.error(StateError('unavailable')),
          retry: (_, _) => null,
        );
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => CatchScreen(
                topBar: const CatchTopBar(
                  variant: CatchTopBarVariant.tabHome,
                  title: 'Today',
                ),
                body: CatchPageBody.screen(
                  child: Consumer(
                    builder: (context, ref, _) =>
                        ref.watch(broken).hasError && says
                        ? CatchSection.failed(
                            title: 'People',
                            message: 'We couldn’t load people',
                            retryLabel: 'Try again',
                            onRetry: () {},
                          )
                        : const CatchSection(
                            title: 'People',
                            children: [CatchText('Nobody yet')],
                          ),
                  ),
                ),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);
        final routerProvider = Provider<GoRouter>((ref) => router);
        await tester.pumpWidget(
          ProviderScope(
            observers: [FailedReadRecorder()],
            overrides: [
              uidProvider.overrideWithValue(const AsyncData(null)),
              appConnectivityProvider.overrideWith(
                (ref) => Stream.value([ConnectivityResult.wifi]),
              ),
              forceUpdateRequiredProvider.overrideWith(
                (ref) => const AsyncData(false),
              ),
              profileLocationInitializerProvider.overrideWith(
                _NoLocationInitializer.new,
              ),
            ],
            child: AppRouterRoot(routerProvider: routerProvider),
          ),
        );
        await tester.pump();
        await tester.pump();
        await pumpFeatureUiFor(tester, const Duration(seconds: 1));
        expect(
          find.byKey(const ValueKey('status_strip.load.incomplete')),
          says ? findsNothing : findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}

class _NoLocationInitializer extends ProfileLocationInitializer {
  @override
  Future<void> build() async {}
}
