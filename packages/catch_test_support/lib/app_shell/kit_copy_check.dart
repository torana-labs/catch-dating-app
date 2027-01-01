import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_discovery/actions/profile_location_initializer.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Pumps [app], an app's real root, on one empty page and fails unless the
/// page finds the app's standard words above it. Without them the kit would
/// speak its own English in every language.
Future<void> expectAppGivesKitWords(
  WidgetTester tester,
  Widget app, {
  required Override Function(GoRouter router) overrideRouter,
}) async {
  CatchCopy? words;
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) {
          words = CatchCopyScope.of(context);
          return const SizedBox.shrink();
        },
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        overrideRouter(router),
        appConnectivityProvider.overrideWith((ref) => const Stream.empty()),
        forceUpdateRequiredProvider.overrideWith(
          (ref) => const AsyncData(false),
        ),
        profileLocationInitializerProvider.overrideWith(
          _NoLocationInitializer.new,
        ),
      ],
      child: app,
    ),
  );
  await tester.pump();
  expect(words, isNotNull, reason: 'The page was never built.');
  expect(words, isNot(same(CatchCopy.english)));
  await tester.pumpWidget(const SizedBox.shrink());
}

class _NoLocationInitializer extends ProfileLocationInitializer {
  @override
  Future<void> build() async {}
}
